import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/artifact_repository.dart';
import '../../data/attraction.dart';
import '../../data/ticket_repository.dart';
import '../../l10n/l10n.dart';
import '../../services/api_client.dart';
import '../../services/device_id.dart';
import '../../state/beacon_scan_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/opening_hours_note.dart';
import 'payment_webview_screen.dart';
import 'ticket_widgets.dart';
import 'tickets_screen.dart';

/// Mua vé tham quan một địa điểm qua Pay2S theo nghiệp vụ vé v1.2 (FE-VE-01):
///
/// 1. Chọn ngày đi trên lịch (`GET /payments/visit-dates`) — mặc định chọn ngày
///    hợp lệ gần nhất; ngày khóa bị làm mờ và chạm vào hiện rõ lý do.
/// 2. Màn xác nhận: hiển thị gói, giá, ngày đi, khung hiệu lực và lưu ý không
///    đổi ngày / không hoàn tiền. Sinh mới `Idempotency-Key` mỗi lần mở màn xác
///    nhận và giữ nguyên khi bấm lại hoặc thử lại sau lỗi mạng.
/// 3. Mở trang thanh toán Pay2S và chỉ đọc kết quả từ `GET /payments/orders/:id`
///    (không dựa vào URL redirect).
class TicketPurchaseScreen extends StatefulWidget {
  const TicketPurchaseScreen({super.key, required this.area});

  final TourismArea area;

  /// Mở trang thanh toán trong WebView. Trong `flutter test` không có
  /// WebView thật nên dùng [openUrl] (gán được) thay thế.
  @visibleForTesting
  static bool inAppPayment = !Platform.environment.containsKey('FLUTTER_TEST');

  /// Mở trang thanh toán ra ngoài khi không dùng WebView.
  @visibleForTesting
  static Future<bool> Function(Uri url) openUrl = (url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  /// Nhịp hỏi lại trạng thái đơn khi đang chờ thanh toán.
  @visibleForTesting
  static Duration pollInterval = const Duration(seconds: 3);

  /// Đồng hồ giả cho widget test.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @override
  State<TicketPurchaseScreen> createState() => _TicketPurchaseScreenState();
}

class _TicketPurchaseScreenState extends State<TicketPurchaseScreen>
    with WidgetsBindingObserver {
  TicketRepository get _repo => TicketRepository.instance;

  bool _loading = true;
  String? _loadError;
  SitePackage? _package;
  VisitDatesSchedule? _schedule;
  List<SitePass> _passes = const [];

  VisitDayOption? _selectedDay;
  bool _confirming = false;

  /// Vé vừa thanh toán thành công trong phiên mở màn này.
  SitePass? _justPurchasedPass;
  bool _paidWithoutPassYet = false;

  /// Lỗi `TICKET_ALREADY_EXISTS`: hiện câu báo kèm nút "Xem vé".
  String? _alreadyExistsMessage;

  PaymentOrder? _order;
  bool _busy = false;
  Timer? _poll;

  /// Trang thanh toán đang mở — đơn xong thì đóng nó.
  Route<void>? _paymentRoute;

  /// Sinh mới mỗi lần mở màn xác nhận; giữ nguyên khi bấm lại hoặc lỗi mạng.
  String? _idempotencyKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  /// Trả tiền xong trên trình duyệt rồi quay lại app → hỏi ngay, khỏi chờ
  /// nhịp hỏi kế tiếp.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isWaiting) _checkOrder();
  }

  bool get _isWaiting => _order?.status == PaymentOrderStatus.pending;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final package = await _repo.packageFor(widget.area.id);
      if (package == null) {
        if (!mounted) return;
        setState(() {
          _package = null;
          _schedule = null;
          _passes = const [];
          _selectedDay = null;
          _loading = false;
        });
        return;
      }
      final results = await Future.wait([
        _repo.getVisitDates(widget.area.id),
        _repo.passes(tourismAreaId: widget.area.id),
      ]);
      if (!mounted) return;
      final schedule = results[0] as VisitDatesSchedule;
      final passes = results[1] as List<SitePass>;
      final previousYmd = _selectedDay?.date;
      final preserved = previousYmd == null
          ? null
          : schedule.dayFor(previousYmd);
      setState(() {
        _package = package;
        _schedule = schedule;
        _passes = passes;
        _selectedDay = (preserved != null && preserved.available)
            ? preserved
            : schedule.firstAvailableDay;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    }
  }

  void _openConfirmation() {
    final day = _selectedDay;
    if (day == null || !day.available) return;
    setState(() {
      _confirming = true;
      _justPurchasedPass = null;
      _paidWithoutPassYet = false;
      _alreadyExistsMessage = null;
      // Sinh mới mỗi lần mở màn xác nhận.
      _idempotencyKey = DeviceId.uuidV4();
    });
  }

  void _leaveConfirmation() {
    if (_isWaiting || _busy) return;
    setState(() {
      _confirming = false;
      _alreadyExistsMessage = null;
      _order = null;
      _idempotencyKey = null;
    });
  }

  Future<void> _openMyTickets() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const TicketsScreen()));
    if (mounted) await _load();
  }

  Future<void> _buy() async {
    final day = _selectedDay;
    if (day == null || !day.available || _busy) return;
    // Giữ nguyên mã idempotency của lần mở màn xác nhận này khi bấm lại hoặc
    // thử lại sau lỗi mạng.
    final key = _idempotencyKey ??= DeviceId.uuidV4();
    setState(() {
      _busy = true;
      _alreadyExistsMessage = null;
    });
    try {
      final order = await _repo.createOrder(
        widget.area.id,
        visitDate: day.date,
        idempotencyKey: key,
        areaName: widget.area.name,
        maxAdvanceDays: _schedule?.maxAdvanceDays ?? 30,
      );
      if (!mounted) return;
      _applyOrder(order);
      if (order.payUrl case final url?) await _openPayment(url);
    } on TicketException catch (e) {
      if (!mounted) return;
      if (e.code == 'TICKET_ALREADY_EXISTS' || e.alreadyOwned) {
        setState(() => _alreadyExistsMessage = e.message);
        _showError(e.message);
      } else {
        _showError(e.message);
      }
    } on ApiException catch (e) {
      if (mounted) _showError(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Huỷ đơn treo (không có link) rồi tạo đơn mới ngay (QA TC_PAY_04).
  Future<void> _cancelStuckAndRetry(PaymentOrder order) async {
    setState(() => _busy = true);
    try {
      await _repo.cancelOrder(order.id);
      if (!mounted) return;
      _poll?.cancel();
      _idempotencyKey = DeviceId.uuidV4();
      setState(() => _order = null);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _showError(e.message);
      }
      return;
    }
    if (mounted) setState(() => _busy = false);
    await _buy();
  }

  Future<void> _cancelLink(PaymentOrder order) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.ticketCancelLink),
        content: Text(l10n.ticketCancelLinkWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.back),
          ),
          TextButton(
            key: const ValueKey('confirm-cancel-link'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        _order?.id != order.id ||
        !_isWaiting) {
      return;
    }
    setState(() => _busy = true);
    try {
      await _repo.cancelLinkedOrder(order.id);
      if (!mounted || _order?.id != order.id) return;
      _poll?.cancel();
      _closePayment();
      _idempotencyKey = DeviceId.uuidV4();
      setState(() => _order = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.ticketOrderCancelled)));
    } on ApiException catch (e) {
      if (mounted) _showError(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPayment(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return _showError(context.l10n.ticketOpenPayFailed);
    if (TicketPurchaseScreen.inAppPayment) {
      final route = _paymentRoute = MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PaymentWebViewScreen(
          url: uri,
          merchantOrderId: _order?.merchantOrderId ?? '',
        ),
      );
      await Navigator.of(context).push(route);
      if (_paymentRoute == route) _paymentRoute = null;
      // Khách tự đóng trang (hoặc trang tự đóng khi Pay2S chuyển hướng về)
      // → luôn đọc trạng thái thật từ GET /payments/orders/:id, không dựa URL.
      if (mounted && _isWaiting) _checkOrder();
      return;
    }
    var opened = false;
    try {
      opened = await TicketPurchaseScreen.openUrl(uri);
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) _showError(context.l10n.ticketOpenPayFailed);
  }

  /// Đơn đã xong (trả, huỷ hoặc hết hạn) mà trang thanh toán còn mở → đóng nó.
  void _closePayment() {
    final route = _paymentRoute;
    _paymentRoute = null;
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  void _applyOrder(PaymentOrder order) {
    setState(() => _order = order);
    _poll?.cancel();
    if (order.status == PaymentOrderStatus.pending && !order.isStuck) {
      _poll = Timer.periodic(
        TicketPurchaseScreen.pollInterval,
        (_) => _checkOrder(),
      );
    }
  }

  bool _checking = false;

  Future<void> _checkOrder({bool manual = false}) async {
    final current = _order;
    if (current == null || _checking || _busy) return;
    _checking = true;
    try {
      final order = await _repo.order(current.id);
      if (!mounted || _order?.id != current.id) return;
      switch (order.status) {
        case PaymentOrderStatus.pending:
          if (manual) _showError(context.l10n.ticketStillPending);
          setState(() => _order = order);
        case PaymentOrderStatus.paid:
          _poll?.cancel();
          _closePayment();
          _idempotencyKey = null;
          BeaconScanController.instance.forgetTicketBeacons();
          unawaited(BeaconScanController.instance.refreshEntranceWatch());
          unawaited(ArtifactRepository.instance.reloadForSession());
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.ticketPaidSuccess)),
          );
          await _load();
          if (!mounted) return;
          final purchasedDate = order.visitDate ?? _selectedDay?.date;
          final createdPass = _passes.where((p) {
            if (p.paymentOrderId == order.id) return true;
            return purchasedDate != null &&
                p.visitDate == purchasedDate &&
                p.isEffective;
          }).firstOrNull;
          setState(() {
            _order = null;
            _confirming = false;
            _justPurchasedPass = createdPass;
            _paidWithoutPassYet = createdPass == null;
          });
        case PaymentOrderStatus.cancelled:
          _poll?.cancel();
          _closePayment();
          _idempotencyKey = DeviceId.uuidV4();
          setState(() => _order = null);
          _showError(context.l10n.ticketOrderCancelled);
        case PaymentOrderStatus.expired:
          _poll?.cancel();
          _closePayment();
          _idempotencyKey = DeviceId.uuidV4();
          setState(() => _order = null);
          _showError(context.l10n.ticketOrderExpiredMessage);
      }
    } on ApiException catch (e) {
      if (manual && mounted) _showError(e.message);
    } finally {
      _checking = false;
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(errorSnackBar(message));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: !_confirming || _isWaiting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _confirming && !_isWaiting) {
          _leaveConfirmation();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _confirming && !_isWaiting
              ? IconButton(
                  key: const ValueKey('confirm-back-button'),
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _leaveConfirmation,
                )
              : null,
          title: Text(
            _confirming ? l10n.ticketConfirmTitle : l10n.ticketTitle,
          ),
          actions: [
            if (_passes.isNotEmpty)
              TextButton(
                onPressed: _openMyTickets,
                child: Text(l10n.ticketViewMyTickets),
              ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            if (_isWaiting) return _checkOrder(manual: true);
            return _load();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              TicketAreaHeader(area: widget.area),
              const SizedBox(height: 20),
              ..._body(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final l10n = context.l10n;
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: 40),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_loadError case final error?) {
      return [
        TicketNotice(icon: Icons.cloud_off_outlined, message: error),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: _load, child: Text(l10n.retry)),
      ];
    }
    final package = _package;
    if (package == null) {
      return [
        TicketNotice(
          icon: Icons.check_circle_outline,
          message: l10n.ticketFreeArea,
        ),
      ];
    }
    if (_confirming && _selectedDay != null) {
      return _confirmationBody(context, package, _selectedDay!);
    }
    return _selectionBody(context, package);
  }

  List<Widget> _selectionBody(BuildContext context, SitePackage package) {
    final l10n = context.l10n;
    final schedule = _schedule;
    final selectedDay = _selectedDay;
    final now = TicketPurchaseScreen.clock();

    return [
      if (_justPurchasedPass case final pass?) ...[
        MyTicketCard(
          pass: pass,
          now: now,
          onActivate: () async {
            final activated = await promptAndActivateTicket(
              context,
              pass: pass,
              method: ActivationMethod.manualApp,
              closingWarningMinutes: schedule?.closingWarningMinutes ?? 30,
              now: TicketPurchaseScreen.clock(),
            );
            if (activated != null && mounted) {
              setState(() => _justPurchasedPass = activated);
              await _load();
            }
          },
        ),
        OutlinedButton.icon(
          onPressed: _openMyTickets,
          icon: const Icon(Icons.confirmation_number_outlined, size: 19),
          label: Text(l10n.ticketViewMyTickets),
        ),
        const SizedBox(height: 20),
      ] else if (_paidWithoutPassYet) ...[
        TicketNotice(
          icon: Icons.check_circle_outline,
          message: l10n.ticketPaidSuccess,
          color: AppColors.success,
        ),
        const SizedBox(height: 16),
      ],
      TicketPackageCard(package: package),
      OpeningHoursNote(tourismAreaId: widget.area.id),
      const SizedBox(height: 20),
      Text(
        l10n.ticketSelectVisitDate,
        style: const TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      const SizedBox(height: 10),
      if (schedule != null) ...[
        VisitDateCalendar(
          schedule: schedule,
          selectedDate: selectedDay?.date,
          now: now,
          onSelectDay: (day) => setState(() => _selectedDay = day),
        ),
        if (schedule.firstAvailableDay == null) ...[
          const SizedBox(height: 12),
          TicketNotice(
            icon: Icons.event_busy_outlined,
            message: schedule.days.any(
              (d) => d.reason == DayUnavailableReason.noOpeningHours,
            )
                ? l10n.visitDayReasonNoOpeningHours
                : l10n.ticketNoAvailableDays,
          ),
        ],
      ],
      const SizedBox(height: 18),
      ElevatedButton.icon(
        key: const ValueKey('continue-confirm-button'),
        onPressed: selectedDay != null && selectedDay.available
            ? _openConfirmation
            : null,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
        ),
        icon: const Icon(Icons.arrow_forward, size: 20),
        label: Text(l10n.ticketContinueConfirm),
      ),
    ];
  }

  List<Widget> _confirmationBody(
    BuildContext context,
    SitePackage package,
    VisitDayOption day,
  ) {
    final l10n = context.l10n;
    // Cùng ngôn ngữ với chữ trên màn hình (l10n), không lấy locale hệ thống —
    // tránh "Wed" lẫn vào giao diện tiếng Việt.
    final localeCode = l10n.localeName.split('_').first;
    final validityWindow = day.opensAt != null && day.closesAt != null
        ? formatValidityWindow(
            day.opensAt!,
            day.closesAt!,
            visitDate: day.date,
            localeCode: localeCode,
          )
        : formatYmdToDdMmYyyy(day.date);
    final order = _order;

    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _confirmRow(l10n.ticketFieldPackage, package.name),
            const Divider(height: 20),
            _confirmRow(
              l10n.ticketFieldPrice,
              formatVnd(package.amount),
              highlight: true,
            ),
            const Divider(height: 20),
            _confirmRow(
              l10n.ticketFieldVisitDate,
              formatYmdToDdMmYyyy(day.date),
            ),
            const Divider(height: 20),
            _confirmRow(l10n.ticketFieldValidityWindow, validityWindow),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Container(
        key: const ValueKey('no-change-no-refund-notice'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.warning.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline,
              size: 20,
              color: AppColors.warning,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.ticketNoChangeNoRefundNotice,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
      if (_alreadyExistsMessage case final existsMsg?) ...[
        const SizedBox(height: 14),
        Container(
          key: const ValueKey('ticket-already-exists-banner'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceTint,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.confirmation_number_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      existsMsg,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const ValueKey('view-my-tickets-button'),
                onPressed: _openMyTickets,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(42),
                ),
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: Text(l10n.ticketViewMyTickets),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 18),
      if (order == null) ...[
        ElevatedButton.icon(
          key: const ValueKey('pay-ticket-button'),
          onPressed: _busy ? null : _buy,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.payment, size: 20),
          label: Text(l10n.ticketPayButton(formatVnd(package.amount))),
        ),
        const SizedBox(height: 8),
        TextButton(
          key: const ValueKey('change-visit-date-button'),
          onPressed: _busy ? null : _leaveConfirmation,
          child: Text(l10n.ticketConfirmChangeDate),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.ticketPayHint,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: AppColors.textSecondary,
          ),
        ),
      ] else if (order.isStuck) ...[
        TicketNotice(
          icon: Icons.error_outline,
          message: l10n.ticketOrderStuck,
          color: AppColors.danger,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const ValueKey('cancel-stuck-order'),
          onPressed: _busy ? null : () => _cancelStuckAndRetry(order),
          icon: const Icon(Icons.refresh, size: 20),
          label: Text(l10n.ticketCancelStuckOrder),
        ),
      ] else
        _waitingCard(context, order),
    ];
  }

  Widget _confirmRow(String label, String value, {bool highlight = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: highlight ? 15.5 : 14,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              color: highlight ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _waitingCard(BuildContext context, PaymentOrder order) {
    final l10n = context.l10n;
    final url = order.payUrl;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.ticketWaitingTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.ticketWaitingBody,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          if (url != null)
            ElevatedButton.icon(
              onPressed: _busy ? null : () => _openPayment(url),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(l10n.ticketOpenPayment),
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => _checkOrder(manual: true),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
            ),
            child: Text(l10n.ticketCheckAgain),
          ),
          if (url != null)
            TextButton(
              key: const ValueKey('cancel-linked-order'),
              onPressed: _busy ? null : () => _cancelLink(order),
              child: Text(l10n.ticketCancelLink),
            ),
        ],
      ),
    );
  }
}
