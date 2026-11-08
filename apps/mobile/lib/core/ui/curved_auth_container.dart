import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';

/// Exact organic wave clipper matching the signature curve from the reference screenshot:
/// Starts lower down on the left, transitions smoothly across a gentle shoulder,
/// and swoops upwards into a crest on the right side.
class OrganicWaveClipper extends CustomClipper<Path> {
  const OrganicWaveClipper();

  @override
  Path getClip(Size size) {
    final path = Path();
    final h = size.height;
    final w = size.width;

    // Start on the left edge (lower down than right)
    final leftY = math.min(48.0, h * 0.12);

    path.moveTo(0, leftY);

    // Smooth organic wave curving across to top-right crest
    path.cubicTo(
      w * 0.38,
      leftY + 4.0,
      w * 0.68,
      0.0,
      w,
      0.0,
    );

    // Down the right edge
    path.lineTo(w, h);
    // Across the bottom
    path.lineTo(0, h);
    path.close();

    return path;
  }

  @override
  bool shouldReclip(covariant OrganicWaveClipper oldClipper) => false;
}

/// Custom painter that draws subtle highlight border along the organic wave edge
class OrganicWaveBorderPainter extends CustomPainter {
  const OrganicWaveBorderPainter({
    required this.color,
    this.strokeWidth = 1.0,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final path = Path();
    final h = size.height;
    final w = size.width;
    final leftY = math.min(48.0, h * 0.12);

    path.moveTo(0, leftY);
    path.cubicTo(
      w * 0.38,
      leftY + 4.0,
      w * 0.68,
      0.0,
      w,
      0.0,
    );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant OrganicWaveBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// CurvedAuthContainer:
/// Provides the signature layout from Image 3:
/// - Top section: Light/soft canvas with dedicated room for illustration
/// - Bottom section: Deep dark organic wave container (#1B1B1B)
class CurvedAuthContainer extends StatelessWidget {
  const CurvedAuthContainer({
    super.key,
    required this.illustration,
    required this.bottomContent,
    this.topTrailing,
    this.illustrationFlex = 52,
    this.bottomFlex = 48,
    this.backgroundColor = Colors.white,
  });

  final Widget illustration;
  final Widget bottomContent;
  final Widget? topTrailing;
  final int illustrationFlex;
  final int bottomFlex;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        top: false,
        bottom: true,
        child: Stack(
          children: [
            Column(
              children: [
                // Top Section: Illustration room
                Expanded(
                  flex: illustrationFlex,
                  child: Container(
                    color: backgroundColor,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.only(top: 48, bottom: 8),
                    child: illustration,
                  ),
                ),

                // Bottom Section: Organic dark wave container
                Expanded(
                  flex: bottomFlex,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Shifted up slightly so the wave crest overlaps the illustration area
                      Positioned(
                        top: -36,
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: ClipPath(
                          clipper: const OrganicWaveClipper(),
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  ShukColors.charcoal,
                                  ShukColors.dark,
                                  ShukColors.dark,
                                ],
                                stops: [0.0, 0.2, 1.0],
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(28, 48, 28, 24),
                              child: bottomContent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Top Trailing (e.g. Skip button)
            if (topTrailing != null)
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12, right: 16),
                    child: topTrailing!,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
