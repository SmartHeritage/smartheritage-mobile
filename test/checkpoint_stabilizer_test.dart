import 'package:flutter_test/flutter_test.dart';
import 'package:smartheritage/services/checkpoint_stabilizer.dart';

const _a = 'aaaaaaaa-0000-4000-8000-00000000000a';
const _b = 'bbbbbbbb-0000-4000-8000-00000000000b';
const _foreign = 'ffffffff-0000-4000-8000-00000000000f';

void main() {
  final t0 = DateTime(2026, 12, 3, 9);
  DateTime at(int seconds) => t0.add(Duration(seconds: seconds));

  CheckpointStabilizer make({CheckpointStabilizerConfig? config}) =>
      CheckpointStabilizer(
        checkpointBeaconIds: [_a, _b.toUpperCase()],
        config: config ?? const CheckpointStabilizerConfig(),
      );

  /// Nạp một nhịp mỗi giây trong [from]..[to] (gồm cả hai đầu).
  List<String?> feed(
    CheckpointStabilizer s,
    int from,
    int to,
    Map<String, int?> Function(int t) sample,
  ) {
    final confirmedAt = <String?>[];
    for (var t = from; t <= to; t++) {
      s.observe(at(t), sample(t));
      confirmedAt.add(s.confirmed);
    }
    return confirmedAt;
  }

  test('mặc định ngưỡng được ghi rõ', () {
    const c = CheckpointStabilizerConfig();
    expect(c.window, const Duration(seconds: 6));
    expect(c.minSamples, 3);
    expect(c.minDwell, const Duration(seconds: 3));
    expect(c.hysteresisDb, 6);
    expect(c.staleTimeout, const Duration(seconds: 8));
  });

  test('tín hiệu ổn định: xác nhận đúng MỘT lần sau đủ mẫu + thời gian dừng',
      () {
    final s = make();
    var changes = 0;
    for (var t = 0; t <= 10; t++) {
      if (s.observe(at(t), {_a: -60})) changes++;
      // Chưa đủ 3 mẫu (t=0,1) + 3 giây dừng (từ t=2) thì chưa xác nhận.
      if (t < 5) expect(s.confirmed, isNull, reason: 't=$t');
    }
    expect(s.confirmed, _a);
    expect(changes, 1);
  });

  test('biên: minDwell = 0, minSamples = 1 → xác nhận ngay nhịp đầu', () {
    final s = make(
      config: const CheckpointStabilizerConfig(
        minSamples: 1,
        minDwell: Duration.zero,
      ),
    );
    expect(s.observe(at(0), {_a: -70}), isTrue);
    expect(s.confirmed, _a);
  });

  test('dao động quanh nhau (< hysteresis) không nhảy qua lại', () {
    final s = make();
    feed(s, 0, 8, (_) => {_a: -60, _b: -75});
    expect(s.confirmed, _a);
    // B mạnh hơn A 1..4 dB, lúc lên lúc xuống: chưa đủ 6 dB → giữ A.
    final history = feed(
      s,
      9,
      40,
      (t) => {_a: -62 + (t.isEven ? 2 : -2), _b: -60 + (t % 3 == 0 ? 1 : -1)},
    );
    expect(history.toSet(), {_a});
  });

  test('beacon khác mạnh hơn rõ rệt (≥ hysteresis) và đủ dừng → đổi một lần',
      () {
    final s = make();
    feed(s, 0, 8, (_) => {_a: -60, _b: -80});
    expect(s.confirmed, _a);
    final history = feed(s, 9, 25, (_) => {_a: -78, _b: -58});
    expect(s.confirmed, _b);
    // Đổi đúng một lần, không quay lại A.
    final firstB = history.indexOf(_b);
    expect(firstB, greaterThan(0));
    expect(history.sublist(firstB).toSet(), {_b});
  });

  test('gai nhiễu ngắn không đủ dừng thì không đổi', () {
    final s = make();
    feed(s, 0, 8, (_) => {_a: -60, _b: -85});
    // B vọt lên 2 nhịp rồi tụt — trung vị cửa sổ không giữ được.
    feed(s, 9, 10, (_) => {_a: -60, _b: -40});
    final after = feed(s, 11, 20, (_) => {_a: -60, _b: -85});
    expect(after.toSet(), {_a});
  });

  test('mất tín hiệu quá staleTimeout → xoá mốc đã xác nhận', () {
    final s = make();
    feed(s, 0, 8, (_) => {_a: -60});
    expect(s.confirmed, _a);
    // Nhịp rỗng (Bluetooth vẫn chạy nhưng không còn nghe thấy A).
    expect(s.observe(at(12), {}), isFalse);
    expect(s.confirmed, _a, reason: 'chưa quá 8 giây');
    expect(s.tick(at(17)), isTrue);
    expect(s.confirmed, isNull);
  });

  test('beacon không thuộc đồ thị (điểm tham quan khác) bị bỏ qua', () {
    final s = make();
    feed(s, 0, 20, (_) => {_foreign: -40, _a: null});
    expect(s.confirmed, isNull);
    expect(s.medianOf(_foreign), isNull);
  });

  test('RSSI không hợp lệ (null, 0, dương, quá yếu) bị bỏ qua', () {
    final s = make();
    feed(s, 0, 20, (t) => {_a: [null, 0, 5, -127][t % 4]});
    expect(s.confirmed, isNull);
    expect(s.isValidRssi(-1), isTrue);
    expect(s.isValidRssi(-110), isTrue);
    expect(s.isValidRssi(-111), isFalse);
  });

  test('nhiều beacon: chọn trung vị mạnh nhất; id không phân biệt hoa thường',
      () {
    final s = make();
    feed(s, 0, 10, (t) => {_a: -70, _b.toUpperCase(): -55 + (t.isEven ? 3 : -3)});
    expect(s.confirmed, _b);
    expect(s.medianOf(_b), closeTo(-55, 3));
  });

  test('cửa sổ trượt: mẫu cũ bị bỏ, trung vị theo mẫu mới', () {
    final s = make();
    feed(s, 0, 5, (_) => {_a: -90});
    feed(s, 6, 12, (_) => {_a: -50});
    expect(s.medianOf(_a), -50);
  });

  test('reset quên hết', () {
    final s = make();
    feed(s, 0, 8, (_) => {_a: -60});
    s.reset();
    expect(s.confirmed, isNull);
    expect(s.medianOf(_a), isNull);
  });
}
