import 'package:flutter/material.dart';

/// Icon trợ lý ảo: đầu robot (ăng-ten, hai tai, mặt có hai mắt) — vẽ theo mẫu
/// người dùng gửi (2026-12-01), bộ Material không có icon nào giống. Tự vẽ để
/// đổi màu/cỡ như [Icon]: tab Trợ lý ảo, trang hiện vật, avatar màn chat.
class AssistantIcon extends StatelessWidget {
  const AssistantIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  final double size;

  /// Bản đặc (mặt tô kín, mắt khoét rỗng) cho tab đang chọn, như cặp icon
  /// viền/đặc của Material.
  final bool filled;

  /// Mặc định lấy màu icon của theme, như [Icon].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _AssistantPainter(
          color ?? iconTheme.color ?? const Color(0xFF000000),
          filled: filled,
        ),
      ),
    );
  }
}

class _AssistantPainter extends CustomPainter {
  const _AssistantPainter(this.color, {required this.filled});

  final Color color;
  final bool filled;

  // Toạ độ trong ô 24×24 (như icon Material), đo theo ảnh mẫu.
  static final _head = RRect.fromLTRBR(
    3.0,
    6.0,
    21.0,
    21.8,
    const Radius.elliptical(6.2, 6.4),
  );

  /// Mặt: viền trên/dưới dày hơn hai bên như ảnh mẫu.
  static final _face = RRect.fromLTRBR(
    4.8,
    8.5,
    19.2,
    19.4,
    const Radius.elliptical(4.4, 4.8),
  );

  /// Hai tai lấn vào trong đầu để hợp thành một khối.
  static final _leftEar = RRect.fromLTRBR(
    1.0,
    11.1,
    5.0,
    17.1,
    const Radius.elliptical(2.0, 2.6),
  );
  static final _rightEar = RRect.fromLTRBR(
    19.0,
    11.1,
    23.0,
    17.1,
    const Radius.elliptical(2.0, 2.6),
  );

  /// Gờ nhỏ ở đỉnh đầu chỗ cắm ăng-ten.
  static const _cap = Rect.fromLTRB(9.3, 5.3, 14.7, 7.1);
  static const _stem = Rect.fromLTRB(11.55, 3.6, 12.45, 6.0);
  static const _ball = Offset(12, 3.0);
  static const _ballRadius = 1.25;

  static final _eyes = Path()
    ..addRRect(
      RRect.fromLTRBR(7.9, 12.6, 9.7, 15.8, const Radius.circular(0.9)),
    )
    ..addRRect(
      RRect.fromLTRBR(14.3, 12.6, 16.1, 15.8, const Radius.circular(0.9)),
    );

  /// Đường bao ngoài: đầu + tai + gờ + ăng-ten. Gộp bằng [Path.combine] để
  /// chỗ nối không lộ mép, và khoét mặt/mắt không cần `saveLayer`.
  static final _outline =
      [
        Path()..addRRect(_leftEar),
        Path()..addRRect(_rightEar),
        Path()..addOval(_cap),
        Path()..addRect(_stem),
        Path()..addOval(Rect.fromCircle(center: _ball, radius: _ballRadius)),
      ].fold(
        Path()..addRRect(_head),
        (a, b) => Path.combine(PathOperation.union, a, b),
      );

  static final _outlined = Path.combine(
    PathOperation.union,
    Path.combine(PathOperation.difference, _outline, Path()..addRRect(_face)),
    _eyes,
  );
  static final _solid = Path.combine(PathOperation.difference, _outline, _eyes);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(
      filled ? _solid : _outlined,
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_AssistantPainter old) =>
      old.color != color || old.filled != filled;
}
