import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import '../services/api_client.dart';
import 'artifact_repository.dart';
import 'beacon_repository.dart';

final RegExp _isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final RegExp _nonNegativeDigits = RegExp(r'^\d+$');

/// Chuyển một thời điểm bất kỳ về giờ Việt Nam (`Asia/Ho_Chi_Minh`, UTC+7)
/// theo đúng hợp đồng VE-API v1.
DateTime toVietnamTime(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 7));

/// `YYYY-MM-DD` theo giờ Việt Nam (UTC+7).
String formatVietnamYmd(DateTime instant) {
  final vn = toVietnamTime(instant);
  final y = vn.year.toString().padLeft(4, '0');
  final m = vn.month.toString().padLeft(2, '0');
  final d = vn.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// `HH:mm` theo giờ Việt Nam (UTC+7).
String formatVietnamHm(DateTime instant) {
  final vn = toVietnamTime(instant);
  final h = vn.hour.toString().padLeft(2, '0');
  final m = vn.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// `2026-12-23` → `23/12`.
String formatYmdToDdMm(String ymd) {
  if (!_isoDatePattern.hasMatch(ymd)) return ymd;
  return '${ymd.substring(8, 10)}/${ymd.substring(5, 7)}';
}

/// `2026-12-23` → `23/12/2026`.
String formatYmdToDdMmYyyy(String ymd) {
  if (!_isoDatePattern.hasMatch(ymd)) return ymd;
  return '${ymd.substring(8, 10)}/${ymd.substring(5, 7)}/${ymd.substring(0, 4)}';
}

/// `2026-12-23` → `DateTime.utc(2026, 12, 23)` để tính thứ trong tuần ổn định.
DateTime? tryParseYmdUtc(String ymd) {
  if (!_isoDatePattern.hasMatch(ymd)) return null;
  final y = int.tryParse(ymd.substring(0, 4));
  final m = int.tryParse(ymd.substring(5, 7));
  final d = int.tryParse(ymd.substring(8, 10));
  if (y == null || m == null || d == null) return null;
  final dt = DateTime.utc(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) return null;
  return dt;
}

/// Khung giờ `08:00 – 17:00`.
String formatVietnamTimeRange(DateTime opensAt, DateTime closesAt) =>
    '${formatVietnamHm(opensAt)} – ${formatVietnamHm(closesAt)}';

/// Khung hiệu lực đầy đủ cho màn xác nhận, ví dụ:
/// - vi: `08:00 – 17:00, thứ Ba 23/12/2026`
/// - en: `08:00 – 17:00, Tue 23/12/2026`
/// - ja: `08:00 – 17:00, 2026/12/23 (火)`
String formatValidityWindow(
  DateTime opensAt,
  DateTime closesAt, {
  String? visitDate,
  String localeCode = 'vi',
}) {
  final range = formatVietnamTimeRange(opensAt, closesAt);
  final ymd = visitDate ?? formatVietnamYmd(opensAt);
  final dt = tryParseYmdUtc(ymd) ?? toVietnamTime(opensAt);
  final weekdayIndex = dt.weekday; // 1 = Mon .. 7 = Sun
  final dmy = formatYmdToDdMmYyyy(ymd);
  return switch (localeCode) {
    'en' => '$range, ${_enWeekday(weekdayIndex)} $dmy',
    'ja' =>
      '$range, ${ymd.replaceAll('-', '/')} (${_jaWeekday(weekdayIndex)})',
    _ => '$range, ${_viWeekday(weekdayIndex)} $dmy',
  };
}

String _viWeekday(int weekday) => switch (weekday) {
  DateTime.monday => 'thứ Hai',
  DateTime.tuesday => 'thứ Ba',
  DateTime.wednesday => 'thứ Tư',
  DateTime.thursday => 'thứ Năm',
  DateTime.friday => 'thứ Sáu',
  DateTime.saturday => 'thứ Bảy',
  _ => 'Chủ nhật',
};

String _enWeekday(int weekday) => switch (weekday) {
  DateTime.monday => 'Mon',
  DateTime.tuesday => 'Tue',
  DateTime.wednesday => 'Wed',
  DateTime.thursday => 'Thu',
  DateTime.friday => 'Fri',
  DateTime.saturday => 'Sat',
  _ => 'Sun',
};

String _jaWeekday(int weekday) => switch (weekday) {
  DateTime.monday => '月',
  DateTime.tuesday => '火',
  DateTime.wednesday => '水',
  DateTime.thursday => '木',
  DateTime.friday => '金',
  DateTime.saturday => '土',
  _ => '日',
};

/// Gói vé đang bán của một địa điểm (`GET /payments/packages`). Mỗi địa điểm
/// có tối đa một gói ACTIVE; không có gói nghĩa là địa điểm miễn phí.
class SitePackage {
  const SitePackage({
    required this.id,
    required this.tourismAreaId,
    required this.name,
    required this.amount,
    this.description,
  });

  factory SitePackage.fromJson(Map<String, dynamic> json) => SitePackage(
    id: _requiredText(json['id']),
    tourismAreaId: _requiredText(json['tourismAreaId']),
    name: _requiredText(json['name']),
    amount: _amount(json['amount']),
    description: _text(json['description']),
  );

  final String id;
  final String tourismAreaId;
  final String name;

  /// Đồng, số nguyên — backend chỉ bán bằng VND.
  final int amount;
  final String? description;
}

/// 5 trạng thái vé (`TicketStatus` — hợp đồng VE-API v1 mục 1 & 3.4).
enum TicketStatus {
  notActivated('NOT_ACTIVATED'),
  activated('ACTIVATED'),
  used('USED'),
  expired('EXPIRED'),
  refunded('REFUNDED');

  const TicketStatus(this.wire);

  final String wire;

  /// Nhóm "Sắp tới / đang dùng": `NOT_ACTIVATED`, `ACTIVATED`.
  bool get isUpcomingOrActive =>
      this == TicketStatus.notActivated || this == TicketStatus.activated;

  /// Nhóm "Lịch sử": `USED`, `EXPIRED`, `REFUNDED`.
  bool get isHistory => !isUpcomingOrActive;

  String label(AppLocalizations l10n) => switch (this) {
    TicketStatus.notActivated => l10n.ticketStatusNotActivated,
    TicketStatus.activated => l10n.ticketStatusActivated,
    TicketStatus.used => l10n.ticketStatusUsed,
    TicketStatus.expired => l10n.ticketStatusExpired,
    TicketStatus.refunded => l10n.ticketStatusRefunded,
  };

  static TicketStatus fromWire(Object? raw) => switch (raw) {
    'NOT_ACTIVATED' => TicketStatus.notActivated,
    'ACTIVATED' => TicketStatus.activated,
    'USED' => TicketStatus.used,
    'EXPIRED' => TicketStatus.expired,
    'REFUNDED' => TicketStatus.refunded,
    _ => throw ApiException(appStrings.invalidServerData),
  };
}

/// Kênh bán vé (`PaymentChannel` — hợp đồng VE-API v1 mục 1).
enum PaymentChannel {
  visitorSelfService('VISITOR_SELF_SERVICE'),
  staffCounter('STAFF_COUNTER');

  const PaymentChannel(this.wire);
  final String wire;

  static PaymentChannel fromWire(Object? raw) => switch (raw) {
    'VISITOR_SELF_SERVICE' => PaymentChannel.visitorSelfService,
    'STAFF_COUNTER' => PaymentChannel.staffCounter,
    _ => throw ApiException(appStrings.invalidServerData),
  };
}

/// Phương thức kích hoạt vé (`ActivationMethod` — hợp đồng VE-API v1 mục 1).
enum ActivationMethod {
  beacon('BEACON'),
  manualApp('MANUAL_APP'),
  staff('STAFF'),
  counterSale('COUNTER_SALE');

  const ActivationMethod(this.wire);
  final String wire;

  static ActivationMethod? tryFromWire(Object? raw) {
    if (raw == null) return null;
    return switch (raw) {
      'BEACON' => ActivationMethod.beacon,
      'MANUAL_APP' => ActivationMethod.manualApp,
      'STAFF' => ActivationMethod.staff,
      'COUNTER_SALE' => ActivationMethod.counterSale,
      _ => throw ApiException(appStrings.invalidServerData),
    };
  }
}

/// Lý do đơn hàng bị đánh dấu "Cần xử lý" (`AttentionReason`).
enum AttentionReason {
  ticketConflict('TICKET_CONFLICT'),
  visitDatePassed('VISIT_DATE_PASSED'),
  amountMismatch('AMOUNT_MISMATCH'),
  paidAfterClosing('PAID_AFTER_CLOSING');

  const AttentionReason(this.wire);
  final String wire;

  static AttentionReason? tryFromWire(Object? raw) {
    if (raw == null) return null;
    return switch (raw) {
      'TICKET_CONFLICT' => AttentionReason.ticketConflict,
      'VISIT_DATE_PASSED' => AttentionReason.visitDatePassed,
      'AMOUNT_MISMATCH' => AttentionReason.amountMismatch,
      'PAID_AFTER_CLOSING' => AttentionReason.paidAfterClosing,
      _ => throw ApiException(appStrings.invalidServerData),
    };
  }
}

/// Lý do một ngày trên lịch không đặt vé được (`DayUnavailableReason` — mục 1 & 3.1).
enum DayUnavailableReason {
  past('PAST'),
  afterClosing('AFTER_CLOSING'),
  tooFar('TOO_FAR'),
  closedWeekday('CLOSED_WEEKDAY'),
  closedDate('CLOSED_DATE'),
  noOpeningHours('NO_OPENING_HOURS');

  const DayUnavailableReason(this.wire);
  final String wire;

  static DayUnavailableReason fromWire(Object? raw) => switch (raw) {
    'PAST' => DayUnavailableReason.past,
    'AFTER_CLOSING' => DayUnavailableReason.afterClosing,
    'TOO_FAR' => DayUnavailableReason.tooFar,
    'CLOSED_WEEKDAY' => DayUnavailableReason.closedWeekday,
    'CLOSED_DATE' => DayUnavailableReason.closedDate,
    'NO_OPENING_HOURS' => DayUnavailableReason.noOpeningHours,
    _ => throw ApiException(appStrings.invalidServerData),
  };

  static DayUnavailableReason? tryFromWire(Object? raw) =>
      raw == null ? null : fromWire(raw);
}

/// Vé tham quan của tài khoản (`GET /payments/passes`, hợp đồng VE-API v1 mục 3.4).
class SitePass {
  const SitePass({
    required this.id,
    required this.paymentOrderId,
    required this.tourismAreaId,
    required this.tourismAreaName,
    required this.packageName,
    required this.amountVnd,
    required this.channel,
    required this.visitDate,
    required this.validFrom,
    required this.validUntil,
    required this.status,
    this.activatedAt,
    this.activationMethod,
    this.usedAt,
    this.expiredAt,
    this.refundedAt,
  });

  factory SitePass.fromJson(Map<String, dynamic> json) => SitePass(
    id: _requiredText(json['id']),
    paymentOrderId: _requiredText(json['paymentOrderId']),
    tourismAreaId: _requiredText(json['tourismAreaId']),
    tourismAreaName: _requiredText(json['tourismAreaName']),
    packageName: _requiredText(json['packageName']),
    amountVnd: _amountVndString(json['amountVnd']),
    channel: PaymentChannel.fromWire(json['channel']),
    visitDate: _requiredIsoDate(json['visitDate']),
    validFrom:
        _date(json['validFrom']) ??
        (throw ApiException(appStrings.invalidServerData)),
    validUntil:
        _date(json['validUntil']) ??
        (throw ApiException(appStrings.invalidServerData)),
    status: TicketStatus.fromWire(json['status']),
    activatedAt: _date(json['activatedAt']),
    activationMethod: ActivationMethod.tryFromWire(json['activationMethod']),
    usedAt: _date(json['usedAt']),
    expiredAt: _date(json['expiredAt']),
    refundedAt: _date(json['refundedAt']),
  );

  final String id;
  final String paymentOrderId;
  final String tourismAreaId;
  final String tourismAreaName;
  final String packageName;

  /// Giá vé (VND nguyên) đã parse từ chuỗi số nguyên `amountVnd` của API.
  final int amountVnd;
  final PaymentChannel channel;

  /// Ngày đi duy nhất (`YYYY-MM-DD`, giờ Việt Nam).
  final String visitDate;

  /// Khung hiệu lực trong ngày đi (`opensAt` → `closesAt`).
  final DateTime validFrom;
  final DateTime validUntil;

  final TicketStatus status;
  final DateTime? activatedAt;
  final ActivationMethod? activationMethod;
  final DateTime? usedAt;
  final DateTime? expiredAt;
  final DateTime? refundedAt;

  /// BR-14: chỉ vé `ACTIVATED` và chưa qua giờ đóng cửa mới mở khóa hiện vật,
  /// thuyết minh và tính năng beacon.
  bool isActiveAt(DateTime now) =>
      status == TicketStatus.activated && validUntil.isAfter(now);

  /// Vé còn hiệu lực theo BR-07 (`NOT_ACTIVATED` hoặc `ACTIVATED`).
  bool get isEffective => status.isUpcomingOrActive;

  /// Vé `NOT_ACTIVATED` có ngày đi đúng hôm nay (theo giờ Việt Nam).
  bool isUnactivatedForToday(DateTime now) =>
      status == TicketStatus.notActivated &&
      visitDate == formatVietnamYmd(now);

  /// Đang nằm trong khung giờ mở cửa của ngày đi (`[validFrom, validUntil)`).
  bool isWithinOpeningHoursAt(DateTime now) =>
      !now.isBefore(validFrom) && now.isBefore(validUntil);

  /// Điều kiện hiện nút "Kích hoạt" trên màn Vé của tôi (mục 3 & 4.2):
  /// vé đang `NOT_ACTIVATED`, ngày đi là hôm nay và đang trong giờ mở cửa.
  bool canActivateManuallyAt(DateTime now) =>
      isUnactivatedForToday(now) && isWithinOpeningHoursAt(now);

  /// BR-17: còn dưới [warningMinutes] phút trước giờ đóng cửa thì cảnh báo.
  bool shouldWarnClosingSoon(DateTime now, {int warningMinutes = 30}) {
    if (warningMinutes <= 0) return false;
    final remaining = validUntil.difference(now);
    return remaining > Duration.zero &&
        remaining < Duration(minutes: warningMinutes);
  }
}

/// Một ngày trong lịch chọn ngày đi (`GET /payments/visit-dates`, mục 3.1).
class VisitDayOption {
  const VisitDayOption({
    required this.date,
    required this.available,
    this.opensAt,
    this.closesAt,
    this.reason,
    this.note,
  });

  factory VisitDayOption.fromJson(Map<String, dynamic> json) {
    final available = _requiredBool(json['available']);
    final opensAt = _date(json['opensAt']);
    final closesAt = _date(json['closesAt']);
    if (available && (opensAt == null || closesAt == null)) {
      throw ApiException(appStrings.invalidServerData);
    }
    return VisitDayOption(
      date: _requiredIsoDate(json['date']),
      available: available,
      opensAt: opensAt,
      closesAt: closesAt,
      reason: DayUnavailableReason.tryFromWire(json['reason']),
      note: _text(json['note']),
    );
  }

  final String date;
  final bool available;
  final DateTime? opensAt;
  final DateTime? closesAt;
  final DayUnavailableReason? reason;
  final String? note;
}

/// Kết quả `GET /payments/visit-dates` (mục 3.1).
class VisitDatesSchedule {
  const VisitDatesSchedule({
    required this.tourismAreaId,
    required this.maxAdvanceDays,
    required this.closingWarningMinutes,
    required this.days,
  });

  factory VisitDatesSchedule.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'];
    if (rawDays is! List) throw ApiException(appStrings.invalidServerData);
    return VisitDatesSchedule(
      tourismAreaId: _requiredText(json['tourismAreaId']),
      maxAdvanceDays: _nonNegativeInt(json['maxAdvanceDays']),
      closingWarningMinutes: _nonNegativeInt(json['closingWarningMinutes']),
      days: [
        for (final item in rawDays) VisitDayOption.fromJson(asJsonMap(item)),
      ],
    );
  }

  final String tourismAreaId;
  final int maxAdvanceDays;
  final int closingWarningMinutes;
  final List<VisitDayOption> days;

  VisitDayOption? dayFor(String ymd) {
    for (final day in days) {
      if (day.date == ymd) return day;
    }
    return null;
  }

  /// Mặc định chọn ngày hợp lệ gần nhất.
  VisitDayOption? get firstAvailableDay {
    final availableDays = days.where((d) => d.available).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return availableDays.firstOrNull;
  }
}

/// Một beacon dùng để kích hoạt vé (`GET /payments/entrance-beacons`, mục 3.6).
class EntranceBeacon {
  const EntranceBeacon({required this.id, required this.identity});

  factory EntranceBeacon.fromJson(Map<String, dynamic> json) {
    // Mục 3.6 ví dụ trường `uuid`, trong khi API nhận diện beacon hiện có dùng
    // `proximityUuid` — chấp nhận cả hai khi đọc để tương thích an toàn.
    final rawUuid = json['uuid'] ?? json['proximityUuid'];
    return EntranceBeacon(
      id: _requiredText(json['id']),
      identity: BeaconIdentity(
        proximityUuid: _requiredText(rawUuid),
        major: _uint16(json['major']),
        minor: _uint16(json['minor']),
      ),
    );
  }

  final String id;
  final BeaconIdentity identity;
}

/// Kết quả `GET /payments/entrance-beacons` (mục 3.6).
class EntranceBeaconsResult {
  const EntranceBeaconsResult({
    required this.tourismAreaId,
    required this.hasDesignatedEntrance,
    required this.beacons,
  });

  factory EntranceBeaconsResult.fromJson(Map<String, dynamic> json) {
    final rawBeacons = json['beacons'];
    if (rawBeacons is! List) throw ApiException(appStrings.invalidServerData);
    return EntranceBeaconsResult(
      tourismAreaId: _requiredText(json['tourismAreaId']),
      hasDesignatedEntrance: _requiredBool(json['hasDesignatedEntrance']),
      beacons: [
        for (final item in rawBeacons) EntranceBeacon.fromJson(asJsonMap(item)),
      ],
    );
  }

  final String tourismAreaId;
  final bool hasDesignatedEntrance;
  final List<EntranceBeacon> beacons;

  bool matches(BeaconIdentity heard) =>
      beacons.any((b) => b.identity == heard);
}

enum PaymentOrderStatus {
  pending,
  paid,
  cancelled,
  expired;

  String label(AppLocalizations l10n) => switch (this) {
    PaymentOrderStatus.pending => l10n.orderStatusPending,
    PaymentOrderStatus.paid => l10n.orderStatusPaid,
    PaymentOrderStatus.cancelled => l10n.orderStatusCancelled,
    PaymentOrderStatus.expired => l10n.orderStatusExpired,
  };
}

/// Đơn mua vé qua Pay2S (`POST/GET /payments/orders`, hợp đồng mục 3.2 & 3.3).
class PaymentOrder {
  const PaymentOrder({
    required this.id,
    required this.tourismAreaId,
    required this.status,
    required this.amount,
    this.packageName = '',
    this.merchantOrderId = '',
    this.payUrl,
    this.visitDate,
    this.paymentExpiresAt,
    this.needsAttention = false,
    this.attentionReason,
    this.initializationFailed = false,
  });

  factory PaymentOrder.fromJson(Map<String, dynamic> json) => PaymentOrder(
    id: _requiredText(json['id']),
    tourismAreaId: _requiredText(json['tourismAreaId']),
    status: switch (json['status']) {
      'PAID' => PaymentOrderStatus.paid,
      'CANCELLED' => PaymentOrderStatus.cancelled,
      'PENDING' => PaymentOrderStatus.pending,
      'EXPIRED' => PaymentOrderStatus.expired,
      _ => throw ApiException(appStrings.invalidServerData),
    },
    amount: _amount(json['amount']),
    packageName: _text(json['packageName']) ?? '',
    merchantOrderId: _text(json['merchantOrderId']) ?? '',
    payUrl: _text(json['payUrl']),
    visitDate: _optionalIsoDate(json['visitDate']),
    paymentExpiresAt: _date(json['paymentExpiresAt']),
    needsAttention: _optionalBool(json['needsAttention']) ?? false,
    attentionReason: AttentionReason.tryFromWire(json['attentionReason']),
    initializationFailed: json['initializationError'] != null,
  );

  final String id;
  final String tourismAreaId;
  final PaymentOrderStatus status;
  final int amount;
  final String packageName;

  /// Mã đơn gửi sang Pay2S (`orderId` bên Pay2S) — dùng nhận ra lúc trang
  /// thanh toán chuyển hướng về sau khi trả.
  final String merchantOrderId;

  /// Link trang thanh toán Pay2S. Null khi Pay2S chưa trả link.
  final String? payUrl;

  /// Ngày đi (`YYYY-MM-DD`) gắn với đơn.
  final String? visitDate;

  /// Thời hạn chờ thanh toán (BR-11, mặc định 15 phút).
  final DateTime? paymentExpiresAt;

  final bool needsAttention;
  final AttentionReason? attentionReason;

  /// Pay2S từ chối/không trả lời lúc tạo link. Đơn vẫn PENDING; khách tự huỷ
  /// được (`POST /payments/orders/:id/cancel`) rồi mua lại.
  final bool initializationFailed;

  /// Đơn chờ mà không có link — không thể trả tiền qua app, chỉ huỷ được.
  bool get isStuck => status == PaymentOrderStatus.pending && payUrl == null;
}

/// Ánh xạ `DayUnavailableReason` sang đúng câu hiển thị của task FE-VE-01 mục 2.
String formatUnavailableDayReason(
  DayUnavailableReason reason,
  AppLocalizations l10n, {
  int maxAdvanceDays = 30,
  String? note,
}) => switch (reason) {
  DayUnavailableReason.past => l10n.visitDayReasonPast,
  DayUnavailableReason.afterClosing => l10n.visitDayReasonAfterClosing,
  DayUnavailableReason.tooFar => l10n.visitDayReasonTooFar(maxAdvanceDays),
  DayUnavailableReason.closedWeekday => l10n.visitDayReasonClosedWeekday,
  DayUnavailableReason.closedDate =>
    note != null && note.trim().isNotEmpty
        ? l10n.visitDayReasonClosedDateWithNote(note.trim())
        : l10n.visitDayReasonClosedDate,
  DayUnavailableReason.noOpeningHours => l10n.visitDayReasonNoOpeningHours,
};

/// Lỗi nghiệp vụ vé đã dịch theo `code` trong hợp đồng VE-API v1 mục 2.
class TicketException implements Exception {
  TicketException(
    this.message, {
    this.code,
    this.alreadyOwned = false,
    this.isNetwork = false,
    this.existingTicketId,
    this.visitDate,
  });

  final String message;
  final String? code;
  final bool alreadyOwned;
  final String? existingTicketId;
  final String? visitDate;

  /// Không gọi được server: giữ nguyên Idempotency-Key để bấm lại không
  /// tạo đơn thứ hai (backend trả lại đúng đơn cũ).
  final bool isNetwork;

  @override
  String toString() => message;
}

/// Dịch [ApiException] sang [TicketException] chỉ dựa vào `code` (hợp đồng mục 2)
/// và mã HTTP hệ thống — tuyệt đối không dò chuỗi trong `message`.
TicketException translateTicketApiError(
  ApiException e, {
  AppLocalizations? l10n,
  String? areaName,
  String? fallbackVisitDate,
  int maxAdvanceDays = 30,
}) {
  if (e.isNetwork) {
    return TicketException(e.message, isNetwork: true, code: e.code);
  }
  final s = l10n ?? appStrings;
  final details = e.details;

  switch (e.code) {
    case 'TICKET_ALREADY_EXISTS':
      final rawDate = details?['visitDate'];
      final ymd = rawDate is String && rawDate.isNotEmpty
          ? rawDate
          : fallbackVisitDate;
      final ticketId = details?['ticketId'];
      final message = areaName != null &&
              areaName.trim().isNotEmpty &&
              ymd != null &&
              ymd.isNotEmpty
          ? s.ticketAlreadyExistsForDate(areaName.trim(), formatYmdToDdMm(ymd))
          : s.ticketAlreadyOwned;
      return TicketException(
        message,
        code: e.code,
        alreadyOwned: true,
        existingTicketId: ticketId is String ? ticketId : null,
        visitDate: ymd,
      );

    case 'VISIT_DATE_INVALID':
      final rawReason = details?['reason'];
      final note = details?['note'];
      final rawMax = details?['maxAdvanceDays'];
      final maxDays = rawMax is int ? rawMax : maxAdvanceDays;
      if (rawReason is String) {
        try {
          final reason = DayUnavailableReason.fromWire(rawReason);
          return TicketException(
            formatUnavailableDayReason(
              reason,
              s,
              maxAdvanceDays: maxDays,
              note: note is String ? note : null,
            ),
            code: e.code,
          );
        } on ApiException {
          // Rơi xuống thông báo mặc định bên dưới nếu reason lạ.
        }
      }
      return TicketException(s.visitDayReasonNoOpeningHours, code: e.code);

    case 'OPENING_HOURS_REQUIRED':
      return TicketException(s.visitDayReasonNoOpeningHours, code: e.code);

    case 'ACTIVATION_TOO_EARLY':
      final rawDate = details?['visitDate'];
      final ymd = rawDate is String && rawDate.isNotEmpty
          ? rawDate
          : (fallbackVisitDate ?? '');
      return TicketException(
        s.ticketActivationTooEarly(formatYmdToDdMm(ymd)),
        code: e.code,
        visitDate: ymd.isEmpty ? null : ymd,
      );

    case 'TICKET_EXPIRED':
      final rawDate = details?['visitDate'];
      final ymd = rawDate is String && rawDate.isNotEmpty
          ? rawDate
          : (fallbackVisitDate ?? '');
      return TicketException(
        s.ticketActivationExpired(formatYmdToDdMm(ymd)),
        code: e.code,
        visitDate: ymd.isEmpty ? null : ymd,
      );

    case 'OUTSIDE_OPENING_HOURS':
      final opensAt = _tryParseInstant(details?['opensAt']);
      final closesAt = _tryParseInstant(details?['closesAt']);
      if (opensAt != null &&
          closesAt != null &&
          areaName != null &&
          areaName.trim().isNotEmpty) {
        return TicketException(
          s.ticketOutsideOpeningHours(
            areaName.trim(),
            formatVietnamHm(opensAt),
            formatVietnamHm(closesAt),
          ),
          code: e.code,
        );
      }
      return TicketException(s.ticketOutsideOpeningHoursGeneric, code: e.code);

    case 'WRONG_SITE':
      final otherId = details?['ticketTourismAreaId'];
      String? resolvedOther;
      if (otherId is String && otherId.isNotEmpty) {
        for (final area in ArtifactRepository.instance.tourismAreas) {
          if (area.id == otherId) {
            resolvedOther = area.name;
            break;
          }
        }
      }
      final label = resolvedOther ?? areaName ?? s.ticketWrongSiteFallbackArea;
      return TicketException(s.ticketWrongSite(label), code: e.code);

    case 'TICKET_NOT_ACTIVATABLE':
      return TicketException(s.ticketNotActivatable, code: e.code);

    case 'BEACON_INVALID':
      return TicketException(s.ticketBeaconInvalid, code: e.code);

    case 'PAY2S_DISABLED':
      return TicketException(s.ticketOnlineDisabled, code: e.code);
  }

  if (e.statusCode == 503) {
    return TicketException(s.ticketOnlineDisabled, code: e.code);
  }
  if (e.statusCode == 404) {
    return TicketException(s.ticketNoPackage, code: e.code);
  }
  if (e.statusCode == 502) {
    return TicketException(s.ticketGatewayError, code: e.code);
  }
  return TicketException(e.message, code: e.code);
}

DateTime? _tryParseInstant(Object? raw) =>
    raw is String && raw.trim().isNotEmpty ? DateTime.tryParse(raw.trim()) : null;

/// Vé tham quan theo địa điểm: gói đang bán, lịch ngày đi, vé đã mua, đơn Pay2S
/// và kích hoạt vé qua beacon cổng hoặc nút kích hoạt.
class TicketRepository {
  TicketRepository({ApiClient? api}) : _api = api ?? ApiClient.instance;

  static TicketRepository? _instance;

  static TicketRepository get instance => _instance ??= TicketRepository();

  @visibleForTesting
  static set instance(TicketRepository repository) => _instance = repository;

  final ApiClient _api;

  /// Gói đang bán của địa điểm, null khi địa điểm không bán vé (miễn phí).
  /// Route public, khách chưa đăng nhập cũng gọi được.
  Future<SitePackage?> packageFor(String tourismAreaId) async {
    final data = await _api.get(
      '/payments/packages',
      query: {'tourismAreaId': tourismAreaId},
    );
    if (data is! List || data.length > 1) {
      throw ApiException(appStrings.invalidServerData);
    }
    if (data.isEmpty) return null;
    final package = SitePackage.fromJson(asJsonMap(data.single));
    if (package.tourismAreaId != tourismAreaId) {
      throw ApiException(appStrings.invalidServerData);
    }
    return package;
  }

  /// Lịch chọn ngày đi của một địa điểm (`GET /payments/visit-dates`, mục 3.1).
  Future<VisitDatesSchedule> getVisitDates(
    String tourismAreaId, {
    String? from,
    String? to,
  }) async {
    final data = await _api.get(
      '/payments/visit-dates',
      query: {
        'tourismAreaId': tourismAreaId,
        'from': ?from,
        'to': ?to,
      },
    );
    final schedule = VisitDatesSchedule.fromJson(asJsonMap(data));
    if (schedule.tourismAreaId != tourismAreaId) {
      throw ApiException(appStrings.invalidServerData);
    }
    return schedule;
  }

  /// Danh sách vé của tài khoản đang đăng nhập (`GET /payments/passes`, mục 3.4).
  Future<List<SitePass>> passes({String? tourismAreaId}) async {
    final data = await _api.get(
      '/payments/passes',
      query: tourismAreaId == null ? null : {'tourismAreaId': tourismAreaId},
    );
    if (data is! List) throw ApiException(appStrings.invalidServerData);
    return [for (final item in data) SitePass.fromJson(asJsonMap(item))];
  }

  /// Danh sách beacon cổng dùng để kích hoạt vé (`GET /payments/entrance-beacons`, mục 3.6).
  Future<EntranceBeaconsResult> getEntranceBeacons(
    String tourismAreaId,
  ) async {
    final data = await _api.get(
      '/payments/entrance-beacons',
      query: {'tourismAreaId': tourismAreaId},
    );
    final result = EntranceBeaconsResult.fromJson(asJsonMap(data));
    if (result.tourismAreaId != tourismAreaId) {
      throw ApiException(appStrings.invalidServerData);
    }
    return result;
  }

  /// Kích hoạt vé `NOT_ACTIVATED` trong ngày đi (`POST /payments/passes/:id/activate`, mục 3.5).
  ///
  /// Với `method: BEACON`, trường `beacon` gửi đúng định danh mà mobile đang gửi
  /// cho API nhận diện beacon hiện có (`proximityUuid`, `major`, `minor`).
  Future<SitePass> activatePass(
    String passId, {
    required ActivationMethod method,
    BeaconIdentity? beacon,
    String? areaName,
    String? visitDate,
  }) async {
    if (method != ActivationMethod.beacon &&
        method != ActivationMethod.manualApp) {
      throw ArgumentError.value(method, 'method');
    }
    if (method == ActivationMethod.beacon && beacon == null) {
      throw ArgumentError.notNull('beacon');
    }
    try {
      final data = await _api.post(
        '/payments/passes/$passId/activate',
        body: {
          'method': method.wire,
          if (method == ActivationMethod.beacon && beacon != null)
            'beacon': beacon.toJson(),
        },
      );
      return SitePass.fromJson(asJsonMap(data));
    } on ApiException catch (e) {
      throw translateTicketApiError(
        e,
        areaName: areaName,
        fallbackVisitDate: visitDate,
      );
    }
  }

  Future<void> cancelLinkedOrder(String id) async {
    final data = await _api.post('/payments/orders/$id/cancel-link');
    final result = PaymentOrder.fromJson(asJsonMap(data));
    if (result.id != id || result.status != PaymentOrderStatus.cancelled) {
      throw ApiException(appStrings.invalidServerData);
    }
  }

  Future<PaymentOrder> order(String id) async {
    final data = await _api.get('/payments/orders/$id');
    return PaymentOrder.fromJson(asJsonMap(data));
  }

  /// Huỷ đơn PENDING chưa từng có link thanh toán (Pay2S lỗi lúc tạo link),
  /// để khách mua lại được thay vì bị kẹt mãi (QA TC_PAY_04).
  Future<PaymentOrder> cancelOrder(String id) async {
    final data = await _api.post('/payments/orders/$id/cancel');
    return PaymentOrder.fromJson(asJsonMap(data));
  }

  /// Tạo đơn Pay2S cho ngày đi đã chọn (`POST /payments/orders`, mục 3.2).
  ///
  /// [idempotencyKey] (UUID) sinh mới mỗi lần mở màn xác nhận và giữ nguyên khi
  /// bấm lại hoặc gọi lại sau lỗi mạng. Đã có đơn `PENDING` cho cùng tài khoản –
  /// địa điểm – ngày đi thì backend trả lại đơn đó với HTTP 200 (BR-08).
  Future<PaymentOrder> createOrder(
    String tourismAreaId, {
    required String visitDate,
    required String idempotencyKey,
    String? areaName,
    int maxAdvanceDays = 30,
  }) async {
    try {
      final data = await _api.post(
        '/payments/orders',
        body: {'tourismAreaId': tourismAreaId, 'visitDate': visitDate},
        headers: {'Idempotency-Key': idempotencyKey},
      );
      return PaymentOrder.fromJson(asJsonMap(data));
    } on ApiException catch (e) {
      throw translateTicketApiError(
        e,
        areaName: areaName,
        fallbackVisitDate: visitDate,
        maxAdvanceDays: maxAdvanceDays,
      );
    }
  }
}

String? _text(Object? raw) {
  if (raw == null) return null;
  if (raw is! String) throw ApiException(appStrings.invalidServerData);
  final text = raw.trim();
  return text.isEmpty ? null : text;
}

String _requiredText(Object? raw) =>
    _text(raw) ?? (throw ApiException(appStrings.invalidServerData));

String _requiredIsoDate(Object? raw) {
  final value = _requiredText(raw);
  if (tryParseYmdUtc(value) == null) {
    throw ApiException(appStrings.invalidServerData);
  }
  return value;
}

String? _optionalIsoDate(Object? raw) {
  if (raw == null) return null;
  return _requiredIsoDate(raw);
}

bool _requiredBool(Object? raw) =>
    raw is bool ? raw : throw ApiException(appStrings.invalidServerData);

bool? _optionalBool(Object? raw) {
  if (raw == null) return null;
  return _requiredBool(raw);
}

int _amount(Object? raw) => raw is int && raw > 0
    ? raw
    : throw ApiException(appStrings.invalidServerData);

int _amountVndString(Object? raw) {
  final text = _requiredText(raw);
  if (!_nonNegativeDigits.hasMatch(text)) {
    throw ApiException(appStrings.invalidServerData);
  }
  final parsed = int.tryParse(text);
  if (parsed == null) throw ApiException(appStrings.invalidServerData);
  return parsed;
}

int _nonNegativeInt(Object? raw) => raw is int && raw >= 0
    ? raw
    : throw ApiException(appStrings.invalidServerData);

int _uint16(Object? raw) => raw is int && raw >= 0 && raw <= 65535
    ? raw
    : throw ApiException(appStrings.invalidServerData);

DateTime? _date(Object? raw) {
  if (raw == null) return null;
  final date = DateTime.tryParse(_requiredText(raw));
  if (date == null) throw ApiException(appStrings.invalidServerData);
  return date.toLocal();
}
