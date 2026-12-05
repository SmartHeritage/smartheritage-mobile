import 'dart:collection';

/// Ngưỡng của [CheckpointStabilizer]. Mặc định chỉnh cho nhịp ranging ~1 Hz
/// của `dchs_flutter_beacon` (iOS CoreLocation / Android AltBeacon) — CHƯA
/// được hiệu chỉnh trên thiết bị thật tại điểm tham quan.
class CheckpointStabilizerConfig {
  const CheckpointStabilizerConfig({
    this.window = const Duration(seconds: 6),
    this.minSamples = 3,
    this.minDwell = const Duration(seconds: 3),
    this.hysteresisDb = 6,
    this.staleTimeout = const Duration(seconds: 8),
    this.minValidRssi = -110,
    this.maxValidRssi = -1,
    this.maxSamplesPerBeacon = 64,
  }) : assert(minSamples >= 1),
       assert(hysteresisDb >= 0);

  /// Chỉ giữ mẫu RSSI trong cửa sổ trượt này.
  final Duration window;

  /// Số mẫu tối thiểu trong cửa sổ để beacon được tính trung vị.
  final int minSamples;

  /// Ứng viên phải giữ vị trí mạnh nhất liên tục chừng này mới được xác nhận.
  final Duration minDwell;

  /// Đang có mốc xác nhận thì beacon khác phải mạnh hơn (trung vị) ít nhất
  /// chừng này dB mới được làm ứng viên thay thế — chống nhảy qua lại.
  final double hysteresisDb;

  /// Mốc đã xác nhận mất tín hiệu quá lâu thì bị xoá.
  final Duration staleTimeout;

  /// RSSI ngoài [minValidRssi]..[maxValidRssi] bị bỏ qua. iOS trả `0` khi
  /// không đo được RSSI cho nhịp đó, nên `0` luôn là không hợp lệ.
  final int minValidRssi;
  final int maxValidRssi;

  /// Chặn bộ nhớ nếu đồng hồ/nhịp quét bất thường.
  final int maxSamplesPerBeacon;
}

/// Ổn định "khách đang ở gần mốc beacon nào" từ các nhịp RSSI nhiễu.
///
/// Thuần Dart, không phụ thuộc Bluetooth/Flutter — test bằng đồng hồ giả.
///
/// Thuật toán (mỗi lần [observe]/[tick] với thời điểm `now`):
/// 1. Bỏ beacon không thuộc [checkpointBeaconIds] (mốc của ĐỒ THỊ đang dùng)
///    và RSSI `null`/`0`/ngoài khoảng hợp lệ.
/// 2. Mỗi beacon giữ cửa sổ trượt các mẫu (t, rssi); bỏ mẫu cũ hơn
///    `now - window`.
/// 3. Beacon có ≥ `minSamples` mẫu trong cửa sổ được tính trung vị RSSI.
///    Beacon có trung vị cao nhất là "dẫn đầu".
/// 4. Mốc đã xác nhận không có mẫu hợp lệ nào trong `staleTimeout` → xoá.
/// 5. Ứng viên = beacon dẫn đầu nếu chưa có mốc xác nhận; nếu đã có, beacon
///    dẫn đầu khác chỉ thành ứng viên khi trung vị của nó cao hơn trung vị
///    của mốc đang xác nhận ít nhất `hysteresisDb` (hoặc mốc đó không còn đủ
///    mẫu).
/// 6. Ứng viên giữ nguyên liên tục ≥ `minDwell` → thành mốc xác nhận.
///
/// Bộ ổn định chỉ ĐỀ XUẤT; giao diện vẫn phải hỏi khách xác nhận trước khi
/// dùng làm điểm bắt đầu hay tính lại tuyến.
class CheckpointStabilizer {
  CheckpointStabilizer({
    required Iterable<String> checkpointBeaconIds,
    this.config = const CheckpointStabilizerConfig(),
  }) : checkpointBeaconIds = {
         for (final id in checkpointBeaconIds) id.toLowerCase(),
       };

  /// Id beacon (registry UUID, chữ thường) là mốc của đồ thị đang dùng.
  final Set<String> checkpointBeaconIds;
  final CheckpointStabilizerConfig config;

  final Map<String, Queue<(DateTime, int)>> _samples = {};
  final Map<String, DateTime> _lastValidAt = {};

  String? _confirmed;
  String? _candidate;
  DateTime? _candidateSince;

  /// Mốc đã ổn định, `null` nếu chưa có.
  String? get confirmed => _confirmed;

  /// Ứng viên đang chờ đủ thời gian dừng (cho debug/test).
  String? get candidate => _candidate;

  /// Nạp một nhịp quét: RSSI theo id beacon. Trả `true` khi [confirmed] đổi.
  bool observe(DateTime at, Map<String, int?> rssiByBeaconId) {
    for (final entry in rssiByBeaconId.entries) {
      final id = entry.key.toLowerCase();
      final rssi = entry.value;
      if (!checkpointBeaconIds.contains(id)) continue;
      if (!isValidRssi(rssi)) continue;
      final q = _samples.putIfAbsent(id, Queue.new)..addLast((at, rssi!));
      while (q.length > config.maxSamplesPerBeacon) {
        q.removeFirst();
      }
      final last = _lastValidAt[id];
      if (last == null || at.isAfter(last)) _lastValidAt[id] = at;
    }
    return tick(at);
  }

  /// Đánh giá lại không kèm mẫu mới (để hết hạn mốc khi không còn nhịp quét).
  /// Trả `true` khi [confirmed] đổi.
  bool tick(DateTime now) {
    final before = _confirmed;
    _prune(now);

    final confirmed = _confirmed;
    if (confirmed != null) {
      final last = _lastValidAt[confirmed];
      if (last == null || now.difference(last) > config.staleTimeout) {
        _confirmed = null;
      }
    }

    String? leader;
    double? leaderMedian;
    final ids = _samples.keys.toList()..sort();
    for (final id in ids) {
      final m = medianOf(id);
      if (m == null) continue;
      if (leaderMedian == null || m > leaderMedian) {
        leader = id;
        leaderMedian = m;
      }
    }

    String? candidate;
    if (leader != null && leader != _confirmed) {
      final current = _confirmed;
      if (current == null) {
        candidate = leader;
      } else {
        final currentMedian = medianOf(current);
        if (currentMedian == null ||
            leaderMedian! - currentMedian >= config.hysteresisDb) {
          candidate = leader;
        }
      }
    }

    if (candidate != _candidate) {
      _candidate = candidate;
      _candidateSince = candidate == null ? null : now;
    }
    final since = _candidateSince;
    if (candidate != null &&
        since != null &&
        now.difference(since) >= config.minDwell) {
      _confirmed = candidate;
      _candidate = null;
      _candidateSince = null;
    }
    return _confirmed != before;
  }

  /// Trung vị RSSI của [beaconId] trong cửa sổ, `null` khi chưa đủ mẫu.
  double? medianOf(String beaconId) {
    final q = _samples[beaconId.toLowerCase()];
    if (q == null || q.length < config.minSamples) return null;
    final values = [for (final s in q) s.$2]..sort();
    final mid = values.length ~/ 2;
    return values.length.isOdd
        ? values[mid].toDouble()
        : (values[mid - 1] + values[mid]) / 2;
  }

  bool isValidRssi(int? rssi) =>
      rssi != null &&
      rssi != 0 &&
      rssi >= config.minValidRssi &&
      rssi <= config.maxValidRssi;

  /// Quên hết (vd. khi đồ thị đổi).
  void reset() {
    _samples.clear();
    _lastValidAt.clear();
    _confirmed = null;
    _candidate = null;
    _candidateSince = null;
  }

  void _prune(DateTime now) {
    final cutoff = now.subtract(config.window);
    _samples.removeWhere((_, q) {
      while (q.isNotEmpty && q.first.$1.isBefore(cutoff)) {
        q.removeFirst();
      }
      return q.isEmpty;
    });
  }
}
