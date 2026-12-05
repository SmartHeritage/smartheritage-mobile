import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../../state/auth_state.dart';
import '../../state/beacon_scan_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/beacon_scan_toggle.dart';

/// Mở trang quét beacon bằng hiệu ứng "nút nở thành trang" (2026-12-01, V2 —
/// nút Bluetooth giữa thanh điều hướng; thay kiểu trượt lên + nút bay bằng
/// Hero, người dùng chê chưa mượt). Phải đăng nhập mới quét. [anchor] gắn vào
/// vòng tròn của nút để biết trang nở ra từ đâu — và co về đâu khi đóng.
Future<void> openBeaconScan(BuildContext context, {GlobalKey? anchor}) async {
  if (!await AuthController.ensureLoggedIn(context)) return;
  if (!context.mounted) return;
  await Navigator.of(context).push(BeaconRevealRoute(anchor: anchor));
}

/// Bấm nút Bluetooth giữa thanh điều hướng V2: đang quét thì **tắt ngay tại
/// chỗ** (2026-12-01, người dùng yêu cầu — khỏi phải mở trang rồi mới tắt; nút
/// tự chạy hiệu ứng tắt khi trạng thái về "tắt", kèm một nhịp rung); đang tắt
/// thì mở trang quét (trang tự bật quét).
void tapBeaconNavButton(BuildContext context, {GlobalKey? anchor}) {
  if (BeaconScanController.instance.isScanning) {
    HapticFeedback.mediumImpact();
    toggleBeaconScan(context);
  } else {
    openBeaconScan(context, anchor: anchor);
  }
}

/// Route của trang quét: một vòng tròn cùng màu nút nở ra từ đúng tâm nút ở
/// thanh điều hướng tới phủ kín màn hình, màu chuyển dần sang nền trang rồi nội
/// dung hiện lên (nút lớn bật vào kiểu lò xo, chữ trôi lên — trong
/// [BeaconScanScreen]). Đóng thì chạy ngược: nội dung mờ đi, trang co về đúng
/// nút. Một chuyển động liền mạch thay cho hai chuyển động chồng nhau của bản
/// trượt lên + Hero.
///
/// Kiểu hộp thoại toàn màn (`fullscreenDialog`): AppBar có nút × thay ←.
@visibleForTesting
class BeaconRevealRoute extends PageRoute<void> {
  BeaconRevealRoute({this.anchor}) : super(fullscreenDialog: true);

  final GlobalKey? anchor;

  /// Vị trí nút lần đo gần nhất — nút có thể đã khuất (vd. đang dựng lại)
  /// đúng lúc cần vẽ.
  Rect? _lastOrigin;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 620);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 480);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => const BeaconScanScreen();

  /// Đo lại mỗi khung hình: lúc đóng, mini-player có thể đã hiện làm nút thu
  /// nhỏ vào trong thanh — trang vẫn co về đúng chỗ nút đang nằm.
  Rect? _origin() {
    final box = anchor?.currentContext?.findRenderObject();
    if (box is RenderBox && box.attached && box.hasSize) {
      _lastOrigin = box.localToGlobal(Offset.zero) & box.size;
    }
    return _lastOrigin;
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Người dùng tắt chuyển động trong cài đặt máy: chỉ mờ dần.
    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    final background = Theme.of(context).scaffoldBackgroundColor;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final v = animation.value;
        final size = MediaQuery.sizeOf(context);
        // Không đo được nút (mở từ chỗ khác, test) thì nở từ giữa mép dưới —
        // chỗ nút giữa thanh hay nằm.
        final origin =
            _origin() ??
            Rect.fromCircle(
              center: Offset(size.width / 2, size.height - 56),
              radius: 32,
            );
        final center = origin.center;
        // Bắt đầu bằng đúng lõi màu của nút (trừ viền trắng ~4 khi nút trồi lên).
        final startRadius = math.max(origin.shortestSide / 2 - 4, 12.0);
        final endRadius = _farthestCorner(center, size);
        final grow = Curves.easeInOutCubic.transform(
          const Interval(0, 0.72).transform(v),
        );
        final radius = lerpDouble(startRadius, endRadius, grow)!;
        // Lòng trong (nền trang) mở nhanh hơn mép ngoài: lúc đầu cả vòng là màu
        // nút, rồi chỉ còn một viền màu nút quét ra và mỏng dần — như mống mắt
        // mở ra. Không pha màu nút với nền (pha đỏ đô với trắng ra hồng đục).
        final opening = Curves.easeInOutCubic.transform(
          const Interval(0.06, 0.62).transform(v),
        );
        // Màu nút lúc này — đang quét thì đỏ đô, tắt thì xám như nút ở thanh.
        final buttonColor = BeaconScanController.instance.isScanning
            ? AppColors.primary
            : Colors.grey.shade500;
        final content = Curves.easeOut.transform(
          const Interval(0.45, 1).transform(v),
        );
        return ClipPath(
          // Đã nở hết thì thôi cắt (khỏi tốn khung hình khi trang đứng yên).
          clipBehavior: v >= 1 ? Clip.none : Clip.antiAlias,
          clipper: _CircleRevealClipper(center: center, radius: radius),
          child: ColoredBox(
            color: background,
            child: CustomPaint(
              // Viền vẽ đè lên nội dung để mép vòng luôn sắc nét.
              foregroundPainter: opening >= 1
                  ? null
                  : _RevealRimPainter(
                      center: center,
                      outer: radius,
                      inner: radius * opening,
                      color: buttonColor,
                    ),
              child: Opacity(opacity: content, child: child),
            ),
          ),
        );
      },
    );
  }

  static double _farthestCorner(Offset c, Size size) => [
    Offset.zero,
    Offset(size.width, 0),
    Offset(0, size.height),
    Offset(size.width, size.height),
  ].map((corner) => (corner - c).distance).reduce(math.max);
}

/// Vành màu nút giữa hai đường tròn đồng tâm [inner]–[outer] (inner 0 = cả
/// hình tròn đặc).
class _RevealRimPainter extends CustomPainter {
  _RevealRimPainter({
    required this.center,
    required this.outer,
    required this.inner,
    required this.color,
  });

  final Offset center;
  final double outer;
  final double inner;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rim = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: center, radius: outer))
      ..addOval(Rect.fromCircle(center: center, radius: inner));
    canvas.drawPath(rim, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RevealRimPainter old) =>
      old.center != center ||
      old.outer != outer ||
      old.inner != inner ||
      old.color != color;
}

class _CircleRevealClipper extends CustomClipper<Path> {
  _CircleRevealClipper({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) =>
      Path()..addOval(Rect.fromCircle(center: center, radius: radius));

  @override
  bool shouldReclip(_CircleRevealClipper old) =>
      old.center != center || old.radius != radius;
}

/// Trang quét beacon: một nút Bluetooth to ở giữa, đang quét thì có sóng lan
/// ra. Mở trang là tự bật quét; bấm nút để bật/tắt.
///
/// Trang này không tự hiện popup: popup "phát hiện hiện vật" vẫn do trang chủ
/// (luôn sống trong IndexedStack của MainShell) nghe [BeaconScanController] và
/// mở bằng navigator gốc, nên nó hiện đè lên trang này như mọi nơi khác. Rời
/// trang thì vẫn quét tiếp — giống công tắc quét ở các chỗ khác.
class BeaconScanScreen extends StatefulWidget {
  const BeaconScanScreen({super.key, this.autoStart = true});

  /// Mở trang là bật quét luôn (khách đã chọn "Quét beacon" thì đừng bắt bấm
  /// thêm lần nữa). Test tắt đi để tự điều khiển.
  final bool autoStart;

  @override
  State<BeaconScanScreen> createState() => _BeaconScanScreenState();
}

class _BeaconScanScreenState extends State<BeaconScanScreen>
    with SingleTickerProviderStateMixin {
  final _scan = BeaconScanController.instance;
  late final AnimationController _waves = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    _scan.addListener(_syncWaves);
    _syncWaves();
    if (widget.autoStart && !_scan.isScanning) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_scan.isScanning) toggleBeaconScan(context);
      });
    }
  }

  @override
  void dispose() {
    _scan.removeListener(_syncWaves);
    _waves.dispose();
    super.dispose();
  }

  /// Sóng chỉ chạy khi đang quét — tắt quét thì dừng hẳn, không tốn khung hình.
  void _syncWaves() {
    if (_scan.isScanning) {
      if (!_waves.isAnimating) _waves.repeat();
    } else {
      _waves.stop();
      _waves.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Theo nhịp mở trang của [BeaconRevealRoute]: nút lớn bật vào kiểu lò xo,
    // chữ trôi lên khi trang đã gần nở hết. Mở kiểu khác (test, route thường)
    // thì animation đã xong sẵn — đứng yên.
    final enter = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final buttonScale = enter.drive(
      Tween(begin: 0.55, end: 1.0).chain(
        CurveTween(curve: const Interval(0.42, 1, curve: Curves.easeOutBack)),
      ),
    );
    final textSlide = enter.drive(
      Tween(begin: const Offset(0, 0.6), end: Offset.zero).chain(
        CurveTween(curve: const Interval(0.55, 1, curve: Curves.easeOutCubic)),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.scanBeaconTitle)),
      body: ListenableBuilder(
        listenable: _scan,
        builder: (context, _) {
          final scanning = _scan.isScanning;
          final zone = _scan.currentZone;
          final error = _scan.startError;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  ScaleTransition(
                    scale: buttonScale,
                    child: _PulseButton(
                      waves: _waves,
                      active: scanning,
                      onTap: () => toggleBeaconScan(context),
                    ),
                  ),
                  const SizedBox(height: 36),
                  SlideTransition(
                    position: textSlide,
                    child: Column(
                      children: [
                        Text(
                          scanning
                              ? (zone == null
                                    ? context.l10n.beaconSearching
                                    : context.l10n.mapYouAreInZone(
                                        zone.name ?? 'beacon',
                                      ))
                              : context.l10n.beaconTapToStart,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          error ??
                              (scanning
                                  ? context.l10n.beaconScanningHint
                                  : context.l10n.beaconIdleHint),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: error == null
                                ? AppColors.textSecondary
                                : AppColors.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 3),
                  if (scanning)
                    TextButton.icon(
                      onPressed: () => toggleBeaconScan(context),
                      icon: const Icon(Icons.bluetooth_disabled),
                      label: Text(context.l10n.beaconStop),
                    ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Nút Bluetooth tròn to; [active] thì có ba vòng sóng lan ra lệch pha nhau.
class _PulseButton extends StatelessWidget {
  const _PulseButton({
    required this.waves,
    required this.active,
    required this.onTap,
  });

  final Animation<double> waves;
  final bool active;
  final VoidCallback onTap;

  static const double _size = 150;

  /// Khung vẽ sóng — sóng lan ra tới gần gấp đôi cỡ nút.
  static const double _area = 290;

  @override
  Widget build(BuildContext context) {
    // Người dùng tắt chuyển động trong cài đặt máy: giữ một vòng tĩnh để vẫn
    // biết là đang quét.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: _area,
      height: _area,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (active)
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: waves,
                builder: (context, _) => CustomPaint(
                  size: const Size.square(_area),
                  painter: _WavePainter(
                    progress: reduceMotion ? 0.35 : waves.value,
                    count: reduceMotion ? 1 : 3,
                  ),
                ),
              ),
            ),
          Semantics(
            button: true,
            label: active
                ? context.l10n.beaconTurnOff
                : context.l10n.beaconTurnOn,
            excludeSemantics: true,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: active
                      ? const [AppColors.primaryLight, AppColors.primaryDark]
                      : [Colors.grey.shade400, Colors.grey.shade600],
                ),
                border: Border.all(color: Colors.white, width: 6),
                boxShadow: [
                  BoxShadow(
                    color: (active ? AppColors.primaryDark : Colors.black)
                        .withValues(alpha: 0.3),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipOval(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: onTap,
                    child: Center(
                      child: Icon(
                        active ? Icons.bluetooth_searching : Icons.bluetooth,
                        size: 68,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Các vòng sóng đồng tâm: mỗi vòng lớn dần từ mép nút ra ngoài và mờ dần.
class _WavePainter extends CustomPainter {
  _WavePainter({required this.progress, required this.count});

  /// 0..1, lặp lại.
  final double progress;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const start = _PulseButton._size / 2;
    final end = size.shortestSide / 2;
    for (var i = 0; i < count; i++) {
      final t = (progress + i / count) % 1;
      final radius = start + (end - start) * Curves.easeOut.transform(t);
      final opacity = (1 - t) * 0.45;
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = AppColors.primary.withValues(alpha: opacity * 0.5),
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = AppColors.primary.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.progress != progress || old.count != count;
}
