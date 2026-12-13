import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Navigation item model for ShukCurvedNavBar
class ShukNavItem {
  const ShukNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.badge = 0,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badge;
}

/// Exact Image 4 animated bottom navigation bar:
/// - Floating rounded bar with smooth curved notch/well cutout
/// - Elevated circular bubble indicator that slides smoothly between tabs
/// - Spring/elastic transition physics
/// - Active label highlighting and micro-bounce
class ShukCurvedNavBar extends StatefulWidget {
  const ShukCurvedNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.backgroundColor = Colors.transparent,
    this.activeColor,
    this.inactiveColor = const Color(0xFF8E8E93),
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<ShukNavItem> items;
  final Color backgroundColor;
  final Color? activeColor;
  final Color inactiveColor;

  Color get resolvedActiveColor => activeColor ?? ShukColors.brand;

  @override
  State<ShukCurvedNavBar> createState() => _ShukCurvedNavBarState();
}

class _ShukCurvedNavBarState extends State<ShukCurvedNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _slideController;
  late final AnimationController _bounceController;
  late Animation<double> _slideAnimation;
  late Animation<double> _bounceAnimation;

  @override
  void initState() {
    super.initState();

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _slideAnimation =
        Tween<double>(
          begin: widget.currentIndex.toDouble(),
          end: widget.currentIndex.toDouble(),
        ).animate(
          CurvedAnimation(
            parent: _slideController,
            curve: Curves.fastOutSlowIn,
          ),
        );

    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );

    _bounceAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 0.82,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.82,
          end: 1.12,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.12,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
    ]).animate(_bounceController);
  }

  @override
  void didUpdateWidget(covariant ShukCurvedNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _slideAnimation =
          Tween<double>(
            begin: _slideAnimation.value,
            end: widget.currentIndex.toDouble(),
          ).animate(
            CurvedAnimation(
              parent: _slideController,
              curve: Curves.easeOutCubic,
            ),
          );

      _slideController.forward(from: 0.0);
      _bounceController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _slideController.dispose();
    _bounceController.dispose();
    super.dispose();
  }

  void _handleTap(int index) {
    if (index == widget.currentIndex) return;
    HapticFeedback.lightImpact();
    widget.onTap(index);
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final activeAccent = widget.activeColor ?? scheme.primary;
    final inactiveInk = widget.activeColor != null
        ? widget.inactiveColor
        : scheme.onSurface.withValues(alpha: isDark ? 0.56 : 0.52);
    const barHeight = 68.0;
    const bubbleSize = 54.0;
    const bubbleRadius = bubbleSize / 2;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 0, 16, math.max(bottomPadding, 10)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final barWidth = constraints.maxWidth;
          final itemCount = widget.items.length;
          final itemWidth = barWidth / itemCount;

          return SizedBox(
            height: barHeight + 16,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 1. Curved Background with Smooth Notch (translucent blur)
                Positioned(
                  top: 14,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedBuilder(
                    animation: _slideAnimation,
                    builder: (context, _) {
                      final activeCenter =
                          (_slideAnimation.value + 0.5) * itemWidth;

                      return ClipPath(
                        clipper: _CurvedBarClipper(activeCenter: activeCenter),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            decoration: BoxDecoration(
                              color: scheme.surface.withValues(
                                alpha: isDark ? 0.90 : 0.88,
                              ),
                              border: Border(
                                top: BorderSide(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : scheme.outlineVariant.withValues(
                                          alpha: 0.6,
                                        ),
                                  width: 1,
                                ),
                              ),
                            ),
                            child: CustomPaint(
                              painter: _CurvedBarPainter(
                                activeCenter: activeCenter,
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.black.withValues(
                                  alpha: isDark ? 0.22 : 0.06,
                                ),
                                isDark: isDark,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // 2. Sliding Elevated Floating Circular Bubble (Image 4 Active Indicator)
                AnimatedBuilder(
                  animation: Listenable.merge([
                    _slideAnimation,
                    _bounceAnimation,
                  ]),
                  builder: (context, _) {
                    final activeCenter =
                        (_slideAnimation.value + 0.5) * itemWidth;
                    final activeItem = widget.items[widget.currentIndex];

                    return Positioned(
                      left: activeCenter - bubbleRadius,
                      top: 0,
                      child: Transform.scale(
                        scale: _bounceAnimation.value,
                        child: Container(
                          width: bubbleSize,
                          height: bubbleSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: activeAccent,
                            boxShadow: [
                              BoxShadow(
                                color: activeAccent.withValues(alpha: 0.42),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            activeItem.selectedIcon,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // 3. Tab destinations (Icons and Labels)
                Positioned(
                  top: 14,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Row(
                    children: List.generate(itemCount, (index) {
                      final item = widget.items[index];
                      final isSelected = widget.currentIndex == index;

                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _handleTap(index),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Top space where floating bubble hovers when active
                              SizedBox(
                                height: 26,
                                child: isSelected
                                    ? const SizedBox.shrink()
                                    : Center(
                                        child: item.badge > 0
                                            ? Badge(
                                                backgroundColor: activeAccent,
                                                textColor: Colors.white,
                                                label: Text(
                                                  item.badge > 99
                                                      ? '99+'
                                                      : '${item.badge}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                child: Icon(
                                                  item.icon,
                                                  size: 23,
                                                  color: inactiveInk,
                                                ),
                                              )
                                            : Icon(
                                                item.icon,
                                                size: 23,
                                                color: inactiveInk,
                                              ),
                                      ),
                              ),
                              const SizedBox(height: 6),
                              // Label text
                              Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected ? activeAccent : inactiveInk,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Clipper that clips the curved bar shape
class _CurvedBarClipper extends CustomClipper<Path> {
  const _CurvedBarClipper({required this.activeCenter});

  final double activeCenter;

  @override
  Path getClip(Size size) {
    const radius = 24.0;
    const cutoutRadius = 36.0;
    const cutoutDepth = 18.0;

    final path = Path();
    final w = size.width;
    final h = size.height;

    path.moveTo(0, radius);
    path.quadraticBezierTo(0, 0, radius, 0);

    final cutoutLeft = (activeCenter - cutoutRadius - 12).clamp(
      radius,
      w - radius,
    );
    final cutoutRight = (activeCenter + cutoutRadius + 12).clamp(
      radius,
      w - radius,
    );

    path.lineTo(cutoutLeft, 0);

    path.cubicTo(
      activeCenter - cutoutRadius,
      0,
      activeCenter - cutoutRadius + 6,
      cutoutDepth,
      activeCenter,
      cutoutDepth,
    );
    path.cubicTo(
      activeCenter + cutoutRadius - 6,
      cutoutDepth,
      activeCenter + cutoutRadius,
      0,
      cutoutRight,
      0,
    );

    path.lineTo(w - radius, 0);
    path.quadraticBezierTo(w, 0, w, radius);
    path.lineTo(w, h - radius);
    path.quadraticBezierTo(w, h, w - radius, h);
    path.lineTo(radius, h);
    path.quadraticBezierTo(0, h, 0, h - radius);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _CurvedBarClipper oldClipper) =>
      oldClipper.activeCenter != activeCenter;
}

/// Painter that draws the rounded floating navigation bar with the smooth curved cutout
class _CurvedBarPainter extends CustomPainter {
  const _CurvedBarPainter({
    required this.activeCenter,
    required this.backgroundColor,
    required this.shadowColor,
    this.isDark = false,
  });

  final double activeCenter;
  final Color backgroundColor;
  final Color shadowColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = 24.0;
    const cutoutRadius = 36.0;
    const cutoutDepth = 18.0;

    final path = Path();
    final shadowPaint = Paint()
      ..color = shadowColor
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);

    final fillPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.1)
          : Colors.white.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final w = size.width;
    final h = size.height;

    // Build the path with curved top notch
    path.moveTo(0, radius);
    path.quadraticBezierTo(0, 0, radius, 0);

    // Left line to start of cutout
    final cutoutLeft = (activeCenter - cutoutRadius - 12).clamp(
      radius,
      w - radius,
    );
    final cutoutRight = (activeCenter + cutoutRadius + 12).clamp(
      radius,
      w - radius,
    );

    path.lineTo(cutoutLeft, 0);

    // Smooth sinusoidal / cubic cutout
    path.cubicTo(
      activeCenter - cutoutRadius,
      0,
      activeCenter - cutoutRadius + 6,
      cutoutDepth,
      activeCenter,
      cutoutDepth,
    );
    path.cubicTo(
      activeCenter + cutoutRadius - 6,
      cutoutDepth,
      activeCenter + cutoutRadius,
      0,
      cutoutRight,
      0,
    );

    // Right line to end
    path.lineTo(w - radius, 0);
    path.quadraticBezierTo(w, 0, w, radius);

    // Bottom right corner
    path.lineTo(w, h - radius);
    path.quadraticBezierTo(w, h, w - radius, h);

    // Bottom left corner
    path.lineTo(radius, h);
    path.quadraticBezierTo(0, h, 0, h - radius);
    path.close();

    // Draw shadow first
    canvas.drawPath(path.shift(const Offset(0, 5)), shadowPaint);
    // Draw bar background
    if (backgroundColor != Colors.transparent) {
      canvas.drawPath(path, fillPaint);
    }
    // Draw subtle border
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _CurvedBarPainter oldDelegate) =>
      oldDelegate.activeCenter != activeCenter ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.isDark != isDark ||
      oldDelegate.shadowColor != shadowColor;
}
