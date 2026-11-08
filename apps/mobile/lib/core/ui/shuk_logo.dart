import 'package:flutter/material.dart';
import '../theme.dart';

/// The Shuk brand logo widget:
/// Displays the signature Shuk script with vibrant orange brush stroke underline.
/// Supports both image asset rendering and scalable vector presentation.
class ShukLogo extends StatelessWidget {
  const ShukLogo({
    super.key,
    this.size = 48,
    this.showWordmark = true,
    this.dark = false,
    this.useAsset = true,
  });

  final double size;
  final bool showWordmark;
  final bool dark;
  final bool useAsset;

  @override
  Widget build(BuildContext context) {
    if (useAsset) {
      final logoAsset = dark
          ? 'assets/images/shuk_logo_dark.png'
          : 'assets/images/shuk_logo_light.png';

      return Image.asset(
        logoAsset,
        width: size * 2.8,
        height: size * 1.5,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Image.asset(
          'assets/images/shuk_logo.png',
          width: size * 2.8,
          height: size * 1.5,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              _buildFallbackWordmark(),
        ),
      );
    }

    return _buildFallbackWordmark();
  }

  Widget _buildFallbackWordmark() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'Shuk',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            letterSpacing: -1.2,
            color: dark ? ShukColors.cream : ShukColors.ink,
          ),
        ),
        const SizedBox(height: 2),
        // Orange brush stroke swoop
        CustomPaint(
          size: Size(size * 1.9, size * 0.22),
          painter: const _BrushSwoopPainter(color: ShukColors.orange),
        ),
      ],
    );
  }
}

/// Custom painter that creates the dynamic tapered brush underline
class _BrushSwoopPainter extends CustomPainter {
  const _BrushSwoopPainter({
    required this.color,
  });

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final w = size.width;
    final h = size.height;

    // Curved crescent swoop tapering from thin left to thick middle and tapered right
    path.moveTo(0, h * 0.85);
    path.quadraticBezierTo(w * 0.45, h * 0.1, w, h * 0.4);
    path.quadraticBezierTo(w * 0.45, h * 0.5, 0, h * 0.85);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BrushSwoopPainter oldDelegate) =>
      oldDelegate.color != color;
}
