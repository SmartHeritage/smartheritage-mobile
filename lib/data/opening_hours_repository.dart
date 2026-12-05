import '../services/api_client.dart';

/// Giờ mở cửa của địa điểm (`GET /tourism-areas/:id/opening-hours`), giờ Việt
/// Nam. Project Owner 05/12/2026: gói đầy đủ có hiệu lực đến giờ đóng cửa; mua
/// ngoài giờ thì có hiệu lực từ lần mở cửa kế tiếp. Địa điểm chưa đặt giờ thì
/// backend trả `hours: null` — gói không hết hạn.
class OpeningHours {
  const OpeningHours({
    required this.openMinute,
    required this.closeMinute,
    required this.weekdays,
    this.openNow,
    this.nextOpensAt,
    this.nextClosesAt,
  });

  /// `null` khi địa điểm chưa đặt giờ mở cửa.
  static OpeningHours? fromJson(Map<String, dynamic> json) {
    final hours = json['hours'];
    if (hours is! Map<String, dynamic>) return null;
    DateTime? date(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toLocal() : null;
    return OpeningHours(
      openMinute: (hours['openMinute'] as num?)?.toInt() ?? 0,
      closeMinute: (hours['closeMinute'] as num?)?.toInt() ?? 1440,
      weekdays: ((hours['weekdays'] as List?) ?? const [])
          .whereType<num>()
          .map((d) => d.toInt())
          .toList(),
      openNow: json['openNow'] as bool?,
      nextOpensAt: date(json['nextOpensAt']),
      nextClosesAt: date(json['nextClosesAt']),
    );
  }

  final int openMinute;
  final int closeMinute;

  /// Thứ theo ISO: 1 = Thứ Hai … 7 = Chủ nhật.
  final List<int> weekdays;
  final bool? openNow;
  final DateTime? nextOpensAt;
  final DateTime? nextClosesAt;

  static String clock(int minute) => minute >= 1440
      ? '24:00'
      : '${(minute ~/ 60).toString().padLeft(2, '0')}:'
            '${(minute % 60).toString().padLeft(2, '0')}';

  /// "08:00–17:00"
  String get timeRange => '${clock(openMinute)}–${clock(closeMinute)}';

  /// "mọi ngày" hoặc "T3, T4, CN" — [everyDay] là chữ đã dịch cho "mọi ngày".
  String days(String everyDay) {
    if (weekdays.length >= 7) return everyDay;
    const short = {1: 'T2', 2: 'T3', 3: 'T4', 4: 'T5', 5: 'T6', 6: 'T7', 7: 'CN'};
    return (weekdays.toList()..sort()).map((d) => short[d] ?? '$d').join(', ');
  }
}

class OpeningHoursRepository {
  OpeningHoursRepository({ApiClient? api}) : _api = api ?? ApiClient.instance;

  static OpeningHoursRepository instance = OpeningHoursRepository();

  final ApiClient _api;

  /// `null` khi địa điểm chưa đặt giờ mở cửa. Lỗi mạng thì ném để bên gọi ẩn
  /// ghi chú (không chặn việc mua gói).
  Future<OpeningHours?> fetch(String tourismAreaId) async {
    final data = await _api.get('/tourism-areas/$tourismAreaId/opening-hours');
    if (data is! Map<String, dynamic>) return null;
    return OpeningHours.fromJson(data);
  }
}
