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

/// Mua vé tham quan một địa điểm qua Pay2S.
///
/// Luồng: tạo đơn (`POST /payments/orders`) → mở trang thanh toán Pay2S ngay
/// trong app ([PaymentWebViewScreen]) → hỏi trạng thái đơn mỗi vài giây tới khi
/// PAID (vé được cấp) hoặc CANCELLED, lúc đó tự đóng trang thanh toán. Backend chỉ biết đơn đã trả khi Pay2S
/// gọi IPN, nên app không tự coi là đã trả.
///
/// Chỉ dành cho người đã đăng nhập — bên gọi hỏi đăng nhập trước khi mở.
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

  @override
  State<TicketPurchaseScreen> createState() => _TicketPurchaseScreenState();
}

class _TicketPurchaseScreenState extends State<TicketPurchaseScreen>
    with WidgetsBindingObserver {
  TicketRepository get _repo => TicketRepository.instance;

  bool _loading = true;
  String? _loadError;
  SitePackage? _package;
  SitePass? _pass;

  PaymentOrder? _order;
  bool _busy = false;
  Timer? _poll;

  /// Trang thanh toán đang mở — đơn xong thì đóng nó.
  Route<void>? _paymentRoute;

  /// Khoá cho lần mua đang làm. Lỗi mạng thì giữ (bấm lại = cùng đơn), lỗi
  /// máy chủ hoặc đơn bị huỷ thì bỏ để lần sau là một lần mua mới.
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
      final results = await Future.wait([
        _repo.packageFor(widget.area.id),
        _repo.passes(),
      ]);
      if (!mounted) return;
      final now = DateTime.now();
      setState(() {
        _package = results[0] as SitePackage?;
        _pass = (results[1] as List<SitePass>)
            .where(
              (p) => p.tourismAreaId == widget.area.id && p.isActiveAt(now),
            )
            .firstOrNull;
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

  Future<void> _buy() async {
    final key = _idempotencyKey ??= DeviceId.uuidV4();
    setState(() => _busy = true);
    try {
      final order = await _repo.createOrder(
        widget.area.id,
        idempotencyKey: key,
      );
      if (!mounted) return;
      _applyOrder(order);
      if (order.payUrl case final url?) await _openPayment(url);
    } on TicketException catch (e) {
      if (!e.isNetwork) _idempotencyKey = null;
      if (!mounted) return;
      if (e.alreadyOwned) {
        await _load();
      } else {
        _showError(e.message);
      }
    } on ApiException catch (e) {
      // Lấy đơn chờ cũ về (sau 409) mà hỏng.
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
      _idempotencyKey = null;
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
      // → hỏi ngay, khỏi chờ nhịp kế tiếp.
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

  /// Đơn đã xong (trả hoặc huỷ) mà trang thanh toán còn mở → đóng nó.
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
    if (current == null || _checking) return;
    _checking = true;
    try {
      final order = await _repo.order(current.id);
      if (!mounted) return;
      switch (order.status) {
        case PaymentOrderStatus.pending:
          if (manual) _showError(context.l10n.ticketStillPending);
          _order = order;
          setState(() {});
        case PaymentOrderStatus.paid:
          _poll?.cancel();
          _closePayment();
          _idempotencyKey = null;
          // Beacon của địa điểm này giờ mở — để bộ quét hỏi backend lại.
          BeaconScanController.instance.forgetTicketBeacons();
          // Danh sách hiện vật đã cache còn khoá audio/mô tả đầy đủ: tải lại
          // ngay để mở khoá, khỏi phải kéo làm mới tay (QA TC_SYNC_06).
          unawaited(ArtifactRepository.instance.reloadForSession());
          setState(() => _order = null);
          // Nền xanh mặc định của snackBarTheme = báo thành công.
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.ticketPaidSuccess)),
          );
          await _load();
        case PaymentOrderStatus.cancelled:
          _poll?.cancel();
          _closePayment();
          _idempotencyKey = null;
          setState(() => _order = null);
          _showError(context.l10n.ticketOrderCancelled);
      }
    } on ApiException catch (e) {
      // Nhịp hỏi tự động lỗi mạng thì lặng lẽ chờ nhịp sau.
      if (manual && mounted) _showError(e.message);
    } finally {
      _checking = false;
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(errorSnackBar(message));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.ticketTitle)),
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
    if (_pass case final pass?) {
      return [
        TicketPassCard(pass: pass, package: _package),
        OpeningHoursNote(tourismAreaId: widget.area.id),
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
    final order = _order;
    return [
      TicketPackageCard(package: package),
      OpeningHoursNote(tourismAreaId: widget.area.id),
      const SizedBox(height: 16),
      if (order == null) ...[
        ElevatedButton.icon(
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
        const SizedBox(height: 10),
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
              onPressed: () => _openPayment(url),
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
        ],
      ),
    );
  }
}
