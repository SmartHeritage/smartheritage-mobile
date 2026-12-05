import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppNavItem {
  const AppNavItem({
    this.icon,
    this.selectedIcon,
    this.iconBuilder,
    required this.label,
    this.badgeCount = 0,
  }) : assert(iconBuilder != null || (icon != null && selectedIcon != null));

  final IconData? icon;
  final IconData? selectedIcon;

  /// Icon tự vẽ (vd. icon trợ lý ảo) thay cho cặp [icon]/[selectedIcon].
  final Widget Function(bool selected, Color color, double size)? iconBuilder;

  /// Tên tab — không hiện chữ trên thanh, chỉ dùng cho trình đọc màn hình.
  final String label;

  /// Số chấm đỏ trên icon (vd. thông báo chưa đọc); 0 thì không hiện.
  final int badgeCount;
}

/// Nút tròn ở giữa thanh (vd. nút quét).
class AppNavCenterButton {
  const AppNavCenterButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active,
    this.anchorKey,
  });

  final IconData icon;

  /// Tên cho trình đọc màn hình (nút chỉ có icon).
  final String label;
  final VoidCallback onTap;

  /// Trạng thái bật/tắt của việc nút điều khiển (V2: quét beacon, 2026-12-01):
  /// `true` = màu nhấn + sóng lan ra quanh nút, `false` = nút xám — cùng quy ước
  /// màu với nút Bluetooth lớn ở trang quét. `null` = nút thường, không có
  /// trạng thái (V1: mở bảng chọn QR/beacon).
  final bool? active;

  /// Gắn vào vòng tròn của nút để nơi khác đo được vị trí nút trên màn hình
  /// (V2: trang quét beacon nở ra từ đúng tâm nút và co về đó khi đóng).
  final GlobalKey? anchorKey;
}

/// Thanh điều hướng dưới, nền trắng nằm sát đáy màn hình như `NavigationBar` cũ —
/// mini-player đặt ngay trên nó thành một khối liền.
///
/// Giữ từ bản trước: chỉ icon (không chữ chú thích), khối chọn trượt sang tab mới,
/// icon đang chọn phóng nhẹ.
///
/// Nút giữa ([centerButton]) có hai dạng, chuyển qua lại có hoạt ảnh: [raiseCenter]
/// thì to và trồi lên khỏi mép trên thanh; không thì nhỏ, nằm gọn trong thanh — dùng
/// khi mini-player đang hiện ngay trên thanh, để nút không đè lên nó. Dạng trồi lên
/// cần Scaffold bật `extendBody` (dải trồi lên trong suốt, thấy nội dung phía sau).
class AppNavBar extends StatelessWidget {
  const AppNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.centerButton,
    this.raiseCenter = false,
  });

  final List<AppNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Có thì chen vào giữa hai nửa [items].
  final AppNavCenterButton? centerButton;

  /// Nút giữa to và trồi lên khỏi thanh (xem mô tả lớp).
  final bool raiseCenter;

  static const double _height = 70;

  /// Khối chọn sau icon: gần vuông, bo góc (không dẹt ngang kiểu viên thuốc).
  static const double _indicatorWidth = 60;
  static const double _indicatorHeight = 54;
  static const double _indicatorRadius = 22;

  /// Nút giữa nằm trong thanh: đường kính, khoảng chừa giữa hai nửa tab.
  static const double _centerSize = 52;
  static const double _centerGap = 76;

  /// Nút giữa trồi lên: đường kính, phần nhô trên mép thanh, khoảng chừa.
  static const double _raisedSize = 70;
  static const double _raisedRise = 24;
  static const double _raisedGap = 82;

  static const _duration = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) {
    final center = centerButton;
    final bottomInset = _bottomInset(context);
    if (center == null) return _bar(gap: 0, bottomInset: bottomInset);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: raiseCenter ? 1 : 0),
      duration: _duration,
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        final rise = _raisedRise * t;
        final size = lerpDouble(_centerSize, _raisedSize, t)!;
        // Tâm nút tính từ mép trên dải trồi lên: trong thanh thì ở giữa thanh,
        // trồi lên thì mép trên nút chạm mép trên dải.
        final centerY = lerpDouble(rise + _height / 2, _raisedSize / 2, t)!;
        // Nút phải nằm trong khung widget này mới bấm được (phần vẽ tràn ra ngoài
        // khung không nhận chạm), nên dải trồi lên là một phần của thanh. Chỗ trống
        // hai bên nút trong dải vẫn để lọt cú chạm xuống nội dung bên dưới.
        return Stack(
          // Sóng lan quanh nút đang quét vẽ tràn ra ngoài khung thanh.
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: EdgeInsets.only(top: rise),
              child: _bar(
                gap: lerpDouble(_centerGap, _raisedGap, t)!,
                bottomInset: bottomInset,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: centerY - size / 2,
              child: Center(
                child: _CenterButton(button: center, size: size, raised: t),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Lề dưới icon. Máy có thanh home (iPhone không nút) thì cho icon lấn xuống vùng
  /// an toàn một đoạn như tab bar iOS — chừa nguyên vùng đó (34pt) thì khoảng trắng
  /// dưới icon quá nhiều; máy không có thì sát đáy, chỉ chừa một chút.
  static double _bottomInset(BuildContext context) {
    final system = MediaQuery.viewPaddingOf(context).bottom;
    return system > 0 ? math.max(system - 14, 8) : 4;
  }

  /// Thanh trắng với các tab; [gap] là khoảng chừa ở giữa cho nút giữa.
  Widget _bar({required double gap, required double bottomInset}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: AppColors.divider)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      // Nền trắng phủ xuống tận đáy màn hình; icon nằm trên [bottomInset].
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SizedBox(
          height: _height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = (constraints.maxWidth - gap) / items.length;
              // Nửa sau của các tab nằm bên phải khoảng chừa cho nút giữa.
              final half = (items.length / 2).ceil();
              final selectedLeft =
                  currentIndex * itemWidth + (currentIndex >= half ? gap : 0);
              return Stack(
                children: [
                  // Khối chọn trượt theo tab đang chọn.
                  AnimatedPositioned(
                    duration: _duration,
                    curve: Curves.easeOutCubic,
                    left: selectedLeft + (itemWidth - _indicatorWidth) / 2,
                    top: (_height - _indicatorHeight) / 2,
                    width: _indicatorWidth,
                    height: _indicatorHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceTint,
                        borderRadius: BorderRadius.circular(_indicatorRadius),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (gap > 0 && i == half) SizedBox(width: gap),
                        Expanded(
                          child: _NavButton(
                            item: items[i],
                            isSelected: i == currentIndex,
                            onTap: () => onTap(i),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CenterButton extends StatefulWidget {
  const _CenterButton({
    required this.button,
    required this.size,
    required this.raised,
  });

  final AppNavCenterButton button;
  final double size;

  /// 0 = nằm trong thanh, 1 = trồi lên (viền trắng tách nút khỏi nội dung phía sau).
  final double raised;

  @override
  State<_CenterButton> createState() => _CenterButtonState();
}

class _CenterButtonState extends State<_CenterButton>
    with TickerProviderStateMixin {
  /// Nhịp sóng lan khi [AppNavCenterButton.active] — chỉ chạy khi đang bật.
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  /// Hiệu ứng tắt (2026-12-01): chạy một lần khi `active` chuyển true → false
  /// — nút nhún xuống rồi bật lại, một vòng sóng thu vào mép nút (ngược với sóng
  /// lan lúc đang quét), cùng lúc màu chuyển sang xám.
  late final AnimationController _off = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  /// Nhún: 1 → 0.82 → 1 (bật lại hơi lố như lò xo).
  static final _offScale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.82,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 35,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.82,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.elasticOut)),
      weight: 65,
    ),
  ]);

  @override
  void initState() {
    super.initState();
    _syncRipple();
  }

  @override
  void didUpdateWidget(_CenterButton old) {
    super.didUpdateWidget(old);
    if (old.button.active != widget.button.active) {
      _syncRipple();
      if (old.button.active == true && widget.button.active == false) {
        _off.forward(from: 0);
      }
    }
  }

  void _syncRipple() {
    if (widget.button.active == true) {
      if (!_ripple.isAnimating) _ripple.repeat();
    } else {
      _ripple
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _ripple.dispose();
    _off.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final button = widget.button;
    final size = widget.size;
    final raised = widget.raised;
    // Tắt thì xám như nút lớn ở trang quét lúc chưa quét; bật (hoặc nút không
    // có trạng thái) thì màu nhấn.
    final isOff = button.active == false;
    // Người dùng tắt chuyển động trong cài đặt máy: một vòng tĩnh thay sóng lan.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    Widget circle = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      width: size,
      height: size,
      // Màu, viền và bóng vẽ bằng decoration ngoài cùng — không vẽ qua `Ink`:
      // Ink chỉ vẽ trong khung chữ nhật của Material nên bóng đổ bị cắt thành một
      // mảng vuông mờ sau nút. Hiệu ứng bấm thì cắt tròn bằng ClipOval.
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isOff
              ? [Colors.grey.shade400, Colors.grey.shade600]
              : const [AppColors.primaryLight, AppColors.primaryDark],
        ),
        border: raised > 0
            ? Border.all(color: Colors.white, width: 4 * raised)
            : null,
        boxShadow: [
          BoxShadow(
            color: (isOff ? Colors.black : AppColors.primaryDark).withValues(
              alpha: lerpDouble(
                isOff ? 0.18 : 0.30,
                isOff ? 0.22 : 0.35,
                raised,
              )!,
            ),
            blurRadius: lerpDouble(10, 18, raised)!,
            offset: Offset(0, lerpDouble(4, 8, raised)!),
          ),
        ],
      ),
      child: ClipOval(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: button.onTap,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Icon(
                  button.icon,
                  key: ValueKey(button.icon),
                  size: lerpDouble(26, 32, raised),
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    circle = AnimatedBuilder(
      animation: _off,
      builder: (context, child) => Transform.scale(
        scale: _off.isAnimating && !reduceMotion
            ? _offScale.transform(_off.value)
            : 1,
        child: child,
      ),
      child: circle,
    );
    // Đo bên ngoài phần nhún (Transform) để vị trí đo được không phụ thuộc
    // nhịp nhún lúc tắt.
    if (button.anchorKey != null) {
      circle = KeyedSubtree(key: button.anchorKey, child: circle);
    }

    return Semantics(
      button: true,
      label: button.label,
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // Sóng thu vào lúc vừa tắt.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _off,
                  builder: (context, _) => _off.isAnimating
                      ? CustomPaint(
                          painter: _CollapsePainter(progress: _off.value),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
            if (button.active == true)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _ripple,
                    builder: (context, _) => CustomPaint(
                      painter: _RipplePainter(
                        progress: reduceMotion ? 0.4 : _ripple.value,
                        count: reduceMotion ? 1 : 2,
                      ),
                    ),
                  ),
                ),
              ),
            circle,
          ],
        ),
      ),
    );
  }
}

/// Vòng sóng thu từ ~1,5 lần cỡ nút về mép nút và mờ dần — "tắt sóng", chạy
/// một lần khi vừa tắt quét.
class _CollapsePainter extends CustomPainter {
  _CollapsePainter({required this.progress});

  /// 0..1.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final end = size.shortestSide / 2;
    final start = end * 1.5;
    final t = Curves.easeIn.transform(progress);
    final radius = start + (end - start) * t;
    final opacity = (1 - progress) * 0.6;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.primary.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_CollapsePainter old) => old.progress != progress;
}

/// Vòng sóng quanh nút giữa đang quét: lớn dần từ mép nút ra ~1,5 lần và mờ
/// dần — như sóng ở trang quét nhưng nhỏ, để không đè các tab hai bên.
class _RipplePainter extends CustomPainter {
  _RipplePainter({required this.progress, required this.count});

  /// 0..1, lặp lại.
  final double progress;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final start = size.shortestSide / 2;
    final end = start * 1.5;
    for (var i = 0; i < count; i++) {
      final t = (progress + i / count) % 1;
      final radius = start + (end - start) * Curves.easeOut.transform(t);
      final opacity = (1 - t) * 0.55;
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = AppColors.primary.withValues(alpha: opacity * 0.35),
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = AppColors.primary.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) =>
      old.progress != progress || old.count != count;
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final AppNavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.primary : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: isSelected,
      label: item.label,
      // Chấm số chỉ là hình — đọc thêm con số cho trình đọc màn hình.
      value: item.badgeCount > 0 ? '${item.badgeCount}' : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Chỉ icon, không chữ chú thích (theo yêu cầu); tên tab vẫn đọc được
        // qua Semantics ở trên cho trình đọc màn hình.
        child: Center(
          child: AnimatedScale(
            scale: isSelected ? 1.1 : 1,
            duration: AppNavBar._duration,
            curve: Curves.easeOutBack,
            child: Badge(
              isLabelVisible: item.badgeCount > 0,
              backgroundColor: AppColors.danger,
              label: Text(item.badgeCount > 9 ? '9+' : '${item.badgeCount}'),
              child:
                  item.iconBuilder?.call(isSelected, color, 30) ??
                  Icon(
                    isSelected ? item.selectedIcon : item.icon,
                    size: 30,
                    color: color,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
