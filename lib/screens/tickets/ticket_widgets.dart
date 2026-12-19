import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/artifact_repository.dart';
import '../../data/attraction.dart';
import '../../data/beacon_repository.dart';
import '../../data/ticket_repository.dart';
import '../../l10n/l10n.dart';
import '../../state/beacon_scan_state.dart';
import '../../theme/app_theme.dart';

/// "50.000 ₫" — backend chỉ bán bằng đồng, số nguyên.
String formatVnd(int amount) =>
    '${NumberFormat.decimalPattern('vi').format(amount)} ₫';

String formatTicketDate(DateTime date) =>
    DateFormat('dd/MM/yyyy HH:mm').format(date);

/// Mỗi trạng thái vé (5 giá trị trong hợp đồng VE-API v1 mục 1) có một màu riêng.
Color ticketStatusColor(TicketStatus status) => switch (status) {
  TicketStatus.notActivated => const Color(0xFF1E6BB8), // xanh dương
  TicketStatus.activated => AppColors.success, // xanh lá đậm
  TicketStatus.used => const Color(0xFF6B625D), // xám nâu
  TicketStatus.expired => const Color(0xFFD47B1E), // cam hổ phách
  TicketStatus.refunded => const Color(0xFF7D3C98), // tím
};

/// Nhãn trạng thái vé có nền nhạt và viền theo màu riêng của từng trạng thái.
class TicketStatusBadge extends StatelessWidget {
  const TicketStatusBadge({super.key, required this.status});

  final TicketStatus status;

  @override
  Widget build(BuildContext context) {
    final color = ticketStatusColor(status);
    return Container(
      key: ValueKey('ticket-status-${status.wire}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        status.label(context.l10n),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Ảnh bìa địa điểm (không có ảnh thì ô màu có icon) cạnh tên + địa chỉ.
class TicketAreaImage extends StatelessWidget {
  const TicketAreaImage({super.key, required this.area, this.size = 56});

  final TourismArea area;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.surfaceTint,
      child: Center(
        child: Icon(
          Icons.account_balance_outlined,
          color: AppColors.primary,
          size: size * 0.45,
        ),
      ),
    );
    final url = area.imageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(
        dimension: size,
        child: url == null
            ? placeholder
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}

class TicketAreaHeader extends StatelessWidget {
  const TicketAreaHeader({super.key, required this.area});

  final TourismArea area;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        TicketAreaImage(area: area, size: 64),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                area.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (area.address case final address?) ...[
                const SizedBox(height: 4),
                Text(
                  address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Gói đang bán: tên, mô tả admin viết, giá.
class TicketPackageCard extends StatelessWidget {
  const TicketPackageCard({super.key, required this.package});

  final SitePackage package;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.confirmation_number_outlined,
                color: AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  package.name,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                formatVnd(package.amount),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          if (package.description case final description?) ...[
            const SizedBox(height: 10),
            Text(
              description,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Lịch chọn ngày đi lấy dữ liệu từ `GET /payments/visit-dates`.
///
/// Ngày không chọn được vẫn chạm vào được (làm mờ, không đổi ngày đang chọn)
/// để hiện rõ lý do theo bảng mục 2 của task FE-VE-01.
class VisitDateCalendar extends StatefulWidget {
  const VisitDateCalendar({
    super.key,
    required this.schedule,
    required this.selectedDate,
    required this.onSelectDay,
    this.now,
    this.onUnavailableTap,
  });

  final VisitDatesSchedule schedule;
  final String? selectedDate;
  final ValueChanged<VisitDayOption> onSelectDay;
  final DateTime? now;
  final void Function(String date, String message)? onUnavailableTap;

  @override
  State<VisitDateCalendar> createState() => _VisitDateCalendarState();
}

class _VisitDateCalendarState extends State<VisitDateCalendar> {
  late DateTime _month;
  String? _unavailableNotice;

  DateTime get _todayVn {
    final vn = toVietnamTime(widget.now ?? DateTime.now());
    return DateTime.utc(vn.year, vn.month, vn.day);
  }

  @override
  void initState() {
    super.initState();
    final initialYmd =
        widget.selectedDate ?? widget.schedule.firstAvailableDay?.date;
    final parsed = initialYmd == null ? null : tryParseYmdUtc(initialYmd);
    final base = parsed ?? _todayVn;
    _month = DateTime.utc(base.year, base.month, 1);
  }

  @override
  void didUpdateWidget(covariant VisitDateCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedDate != oldWidget.selectedDate &&
        widget.selectedDate != null) {
      final parsed = tryParseYmdUtc(widget.selectedDate!);
      if (parsed != null &&
          (parsed.year != _month.year || parsed.month != _month.month)) {
        _month = DateTime.utc(parsed.year, parsed.month, 1);
      }
    }
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime.utc(_month.year, _month.month + delta, 1);
      _unavailableNotice = null;
    });
  }

  List<String> _weekdayLabels(String localeCode) => switch (localeCode) {
    'en' => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
    'ja' => const ['月', '火', '水', '木', '金', '土', '日'],
    _ => const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'],
  };

  (DayUnavailableReason, String?) _fallbackReason(DateTime dayUtc) {
    if (widget.schedule.days.isEmpty) {
      return (DayUnavailableReason.noOpeningHours, null);
    }
    final today = _todayVn;
    if (dayUtc.isBefore(today)) {
      return (DayUnavailableReason.past, null);
    }
    final diffDays = dayUtc.difference(today).inDays;
    if (diffDays > widget.schedule.maxAdvanceDays) {
      return (DayUnavailableReason.tooFar, null);
    }
    // Nếu mọi ngày trong lịch trả về đều là NO_OPENING_HOURS thì giữ cùng lý do.
    final allNoHours = widget.schedule.days.every(
      (d) => !d.available && d.reason == DayUnavailableReason.noOpeningHours,
    );
    if (allNoHours) {
      return (DayUnavailableReason.noOpeningHours, null);
    }
    return (DayUnavailableReason.closedWeekday, null);
  }

  void _handleDayTap(DateTime dayUtc, String ymd, VisitDayOption? option) {
    final l10n = context.l10n;
    if (option != null && option.available) {
      setState(() => _unavailableNotice = null);
      widget.onSelectDay(option);
      return;
    }
    final (reason, note) = option != null && option.reason != null
        ? (option.reason!, option.note)
        : _fallbackReason(dayUtc);
    final message = formatUnavailableDayReason(
      reason,
      l10n,
      maxAdvanceDays: widget.schedule.maxAdvanceDays,
      note: note,
    );
    setState(() => _unavailableNotice = message);
    widget.onUnavailableTap?.call(ymd, message);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final localeCode = l10n.localeName.split('_').first;
    final daysInMonth = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final leadingBlanks = _month.weekday - DateTime.monday; // 0..6
    final totalCells = leadingBlanks + daysInMonth;
    final rowCount = (totalCells / 7).ceil();
    final todayYmd =
        '${_todayVn.year.toString().padLeft(4, '0')}-'
        '${_todayVn.month.toString().padLeft(2, '0')}-'
        '${_todayVn.day.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                key: const ValueKey('calendar-prev-month'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  l10n.calendarMonthYear(_month.month, _month.year),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('calendar-next-month'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final label in _weekdayLabels(localeCode))
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var row = 0; row < rowCount; row++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(
                      child: _buildCell(
                        cellIndex: row * 7 + col,
                        leadingBlanks: leadingBlanks,
                        daysInMonth: daysInMonth,
                        todayYmd: todayYmd,
                      ),
                    ),
                ],
              ),
            ),
          if (_unavailableNotice case final reasonText?) ...[
            const SizedBox(height: 8),
            Container(
              key: const ValueKey('visit-day-unavailable-reason'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.surfaceTint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 17,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      reasonText,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCell({
    required int cellIndex,
    required int leadingBlanks,
    required int daysInMonth,
    required String todayYmd,
  }) {
    final dayNum = cellIndex - leadingBlanks + 1;
    if (dayNum < 1 || dayNum > daysInMonth) {
      return const SizedBox(height: 40);
    }
    final ymd =
        '${_month.year.toString().padLeft(4, '0')}-'
        '${_month.month.toString().padLeft(2, '0')}-'
        '${dayNum.toString().padLeft(2, '0')}';
    final dayUtc = DateTime.utc(_month.year, _month.month, dayNum);
    final option = widget.schedule.dayFor(ymd);
    final available = option?.available ?? false;
    final selected = available && widget.selectedDate == ymd;
    final isToday = ymd == todayYmd;

    return Padding(
      padding: const EdgeInsets.all(2),
      child: GestureDetector(
        key: ValueKey('visit-day-$ymd'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _handleDayTap(dayUtc, ymd, option),
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : available
                ? Colors.transparent
                : AppColors.divider.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(8),
            border: isToday && !selected
                ? Border.all(color: AppColors.primary, width: 1.2)
                : null,
          ),
          child: Opacity(
            opacity: available ? 1.0 : 0.38,
            child: Text(
              '$dayNum',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected || isToday
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: selected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thẻ vé trong màn "Vé của tôi" (mục 3 task FE-VE-01):
/// địa điểm, ngày đi, khung giờ, nhãn trạng thái (5 màu riêng), giá,
/// dòng "Hiệu lực đến 17:00 hôm nay" cho vé `ACTIVATED`, và nút "Kích hoạt"
/// khi vé `NOT_ACTIVATED` có ngày đi là hôm nay và đang trong giờ mở cửa.
class MyTicketCard extends StatelessWidget {
  const MyTicketCard({
    super.key,
    required this.pass,
    this.now,
    this.onActivate,
    this.activating = false,
  });

  final SitePass pass;
  final DateTime? now;
  final VoidCallback? onActivate;
  final bool activating;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currentInstant = now ?? DateTime.now();
    final showActivate = pass.canActivateManuallyAt(currentInstant);
    final closeTime = formatVietnamHm(pass.validUntil);
    final timeRange = formatVietnamTimeRange(pass.validFrom, pass.validUntil);

    return Container(
      key: ValueKey('ticket-card-${pass.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: pass.status == TicketStatus.activated
              ? AppColors.success.withValues(alpha: 0.45)
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pass.tourismAreaName,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      pass.packageName,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TicketStatusBadge(status: pass.status),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.event_outlined,
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                formatYmdToDdMmYyyy(pass.visitDate),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 14),
              const Icon(
                Icons.schedule_outlined,
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  timeRange,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Text(
                formatVnd(pass.amountVnd),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          if (pass.status == TicketStatus.activated) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.verified_outlined,
                  size: 16,
                  color: AppColors.success,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.ticketValidUntilToday(closeTime),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.success,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (showActivate && onActivate != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: ValueKey('activate-ticket-${pass.id}'),
                onPressed: activating ? null : onActivate,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                ),
                icon: activating
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.play_circle_outline, size: 19),
                label: Text(l10n.ticketActivateButton),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Một dòng thông báo có icon (địa điểm miễn phí, lỗi tải, đơn bị kẹt…).
class TicketNotice extends StatelessWidget {
  const TicketNotice({
    super.key,
    required this.icon,
    required this.message,
    this.color = AppColors.textSecondary,
  });

  final IconData icon;
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hộp thoại xác nhận kích hoạt vé (dùng chung cho cả beacon cổng 4.1 và nút
/// Kích hoạt 4.2), kèm cảnh báo BR-17 khi còn dưới [closingWarningMinutes] phút.
///
/// Trả `true` khi khách bấm Kích hoạt, `false` hoặc `null` khi chọn Để sau.
Future<bool?> showTicketActivationConfirmDialog(
  BuildContext context, {
  required SitePass pass,
  int closingWarningMinutes = 30,
  DateTime? now,
}) {
  final l10n = context.l10n;
  final current = now ?? DateTime.now();
  final closeTime = formatVietnamHm(pass.validUntil);
  final warnClosingSoon = pass.shouldWarnClosingSoon(
    current,
    warningMinutes: closingWarningMinutes,
  );

  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Text(l10n.ticketActivateDialogTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.ticketActivateDialogBody(pass.tourismAreaName, closeTime),
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.45,
              color: AppColors.textPrimary,
            ),
          ),
          if (warnClosingSoon) ...[
            const SizedBox(height: 12),
            Container(
              key: const ValueKey('closing-soon-warning'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 19,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.ticketClosingSoonWarning(closeTime),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('activation-later-button'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.ticketActivateLater),
        ),
        ElevatedButton(
          key: const ValueKey('activation-confirm-button'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(110, 42),
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.ticketActivateButton),
        ),
      ],
    ),
  );
}

/// Thực hiện trọn vẹn luồng hỏi hộp thoại → gọi API kích hoạt → mở khóa hiện
/// vật ngay trên phiên hiện tại (mục 4.1 – 4.4 task FE-VE-01).
Future<SitePass?> promptAndActivateTicket(
  BuildContext context, {
  required SitePass pass,
  required ActivationMethod method,
  BeaconIdentity? beacon,
  int closingWarningMinutes = 30,
  DateTime? now,
  VoidCallback? onSnoozed,
  VoidCallback? onConfirmed,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final confirmed = await showTicketActivationConfirmDialog(
    context,
    pass: pass,
    closingWarningMinutes: closingWarningMinutes,
    now: now,
  );
  if (confirmed != true) {
    onSnoozed?.call();
    return null;
  }
  // Khách đã xác nhận: lúc này mới báo bên gọi để hiện trạng thái đang gửi.
  onConfirmed?.call();
  try {
    final activated = await TicketRepository.instance.activatePass(
      pass.id,
      method: method,
      beacon: beacon,
      areaName: pass.tourismAreaName,
      visitDate: pass.visitDate,
    );
    // 4.4: Mở khóa hiện vật và beacon ngay, không cần khởi động lại app.
    BeaconScanController.instance.onPassActivated(activated.id);
    unawaited(ArtifactRepository.instance.reloadForSession());
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.ticketActivatedSuccess(activated.tourismAreaName)),
        ),
      );
    return activated;
  } on TicketException catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(errorSnackBar(e.message));
    return null;
  }
}
