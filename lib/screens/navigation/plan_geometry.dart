import 'package:flutter/rendering.dart';

import '../../data/navigation_models.dart';

/// Đổi toạ độ sơ đồ (tỉ lệ 0..1 từ góc trên trái ảnh) sang toạ độ trong
/// khung vẽ [box]. Đúng phép đổi `x * maxWidth, y * maxHeight` mà
/// FloorPlanScreen dùng để đặt ghim — tuyến, ghim và ảnh cùng nằm trong một
/// khung AspectRatio bên trong InteractiveViewer, nên phóng to/thu nhỏ không
/// làm chúng lệch nhau.
Offset planToBox(double x, double y, Size box) =>
    Offset(x * box.width, y * box.height);

/// Node gần điểm chạm [local] nhất (cùng hệ toạ độ khung [box]), trong bán
/// kính [maxDistance] điểm ảnh logic. `null` khi chạm quá xa mọi node.
String? nearestNodeId(
  List<NavNode> nodes,
  Offset local,
  Size box, {
  double maxDistance = 40,
}) {
  if (box.isEmpty) return null;
  String? best;
  var bestDistance = double.infinity;
  for (final n in nodes) {
    final d = (planToBox(n.x, n.y, box) - local).distance;
    if (d < bestDistance) {
      best = n.id;
      bestDistance = d;
    }
  }
  return bestDistance <= maxDistance ? best : null;
}

/// Vẽ đồ thị lối đi (mờ, khi đang chọn điểm trên sơ đồ) và tuyến backend
/// trả về. Không bao giờ tự nối thẳng điểm đầu với điểm cuối: chỉ vẽ đúng các
/// node theo thứ tự trong [route].
class NavigationRoutePainter extends CustomPainter {
  const NavigationRoutePainter({
    this.route = const [],
    this.graphEdges = const [],
    this.routeColor = const Color(0xFF1E88E5),
    this.graphColor = const Color(0x668C2B21),
  });

  /// Node của tuyến theo thứ tự đi (toạ độ 0..1).
  final List<NavNode> route;

  /// Cạnh đồ thị (cặp node, toạ độ 0..1) — chỉ để gợi ý khi chọn tay.
  final List<(NavNode, NavNode)> graphEdges;
  final Color routeColor;
  final Color graphColor;

  /// Các điểm của polyline tuyến trong khung [size].
  static List<Offset> routePoints(List<NavNode> route, Size size) => [
    for (final n in route) planToBox(n.x, n.y, size),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (graphEdges.isNotEmpty) {
      final edgePaint = Paint()
        ..color = graphColor
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      for (final (a, b) in graphEdges) {
        canvas.drawLine(
          planToBox(a.x, a.y, size),
          planToBox(b.x, b.y, size),
          edgePaint,
        );
      }
    }
    if (route.length < 2) return;
    final points = routePoints(route, size);
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..strokeWidth = 9
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = routeColor
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(NavigationRoutePainter old) =>
      !identical(old.route, route) ||
      !identical(old.graphEdges, graphEdges) ||
      old.routeColor != routeColor ||
      old.graphColor != graphColor;
}
