import 'dart:math' as math;
import 'package:flutter/material.dart';

/// 3D Neumorphic Wave / Flame Emblem
/// Renders the three-layered glossy ribbon emblem featured in the Shuk design.
class NeumorphicWaveLogo extends StatelessWidget {
  const NeumorphicWaveLogo({
    super.key,
    this.size = 64.0,
    this.withCard = false,
    this.cardSize = 130.0,
    this.isDark = false,
  });

  final double size;
  final bool withCard;
  final double cardSize;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final emblem = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GlossyWavePainter(),
      ),
    );

    if (!withCard) return emblem;

    return Container(
      width: cardSize,
      height: cardSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cardSize * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF222634), Color(0xFF161822)]
              : const [Colors.white, Color(0xFFF1F5FA)],
        ),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.90),
          width: 1.6,
        ),
        boxShadow: [
          // Light highlight top-left
          BoxShadow(
            color: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.white.withValues(alpha: 0.95),
            offset: const Offset(-8, -8),
            blurRadius: 18,
          ),
          // Deep shadow bottom-right
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.50)
                : const Color(0xFF7A93B5).withValues(alpha: 0.28),
            offset: const Offset(8, 12),
            blurRadius: 22,
          ),
          // Ambient soft glow
          BoxShadow(
            color: const Color(0xFF2563EB).withValues(alpha: isDark ? 0.12 : 0.08),
            offset: const Offset(0, 6),
            blurRadius: 20,
          ),
        ],
      ),
      child: emblem,
    );
  }
}

class _GlossyWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Center coordinates
    canvas.save();

    // 1. Right/Top Petal (Ice-white / Periwinkle glossy flame)
    final rightPetalPath = Path()
      ..moveTo(w * 0.52, h * 0.12)
      ..cubicTo(w * 0.60, h * 0.18, w * 0.76, h * 0.32, w * 0.74, h * 0.48)
      ..cubicTo(w * 0.72, h * 0.60, w * 0.64, h * 0.68, w * 0.54, h * 0.72)
      ..cubicTo(w * 0.59, h * 0.60, w * 0.61, h * 0.45, w * 0.56, h * 0.32)
      ..cubicTo(w * 0.53, h * 0.24, w * 0.50, h * 0.17, w * 0.52, h * 0.12)
      ..close();

    final rightGradient = LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: const [
        Color(0xFFFFFFFF),
        Color(0xFFE2EBF8),
        Color(0xFFC7D9F5),
        Color(0xFF9CBDF0),
      ],
      stops: const [0.0, 0.3, 0.7, 1.0],
    );

    final rightPaint = Paint()
      ..shader = rightGradient.createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    // Drop shadow for right petal
    canvas.drawShadow(rightPetalPath, const Color(0x332563EB), 6.0, true);
    canvas.drawPath(rightPetalPath, rightPaint);

    // Right petal glossy highlight
    final rightHighlightPath = Path()
      ..moveTo(w * 0.54, h * 0.15)
      ..cubicTo(w * 0.62, h * 0.22, w * 0.71, h * 0.34, w * 0.70, h * 0.45)
      ..cubicTo(w * 0.66, h * 0.35, w * 0.58, h * 0.25, w * 0.54, h * 0.15)
      ..close();
    final rightHighlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..style = PaintingStyle.fill;
    canvas.drawPath(rightHighlightPath, rightHighlightPaint);

    // 2. Center Petal (Vibrant Azure / Cobalt Blue)
    final centerPetalPath = Path()
      ..moveTo(w * 0.46, h * 0.16)
      ..cubicTo(w * 0.56, h * 0.22, w * 0.68, h * 0.38, w * 0.65, h * 0.56)
      ..cubicTo(w * 0.62, h * 0.68, w * 0.52, h * 0.80, w * 0.42, h * 0.84)
      ..cubicTo(w * 0.48, h * 0.72, w * 0.50, h * 0.55, w * 0.46, h * 0.40)
      ..cubicTo(w * 0.43, h * 0.30, w * 0.41, h * 0.22, w * 0.46, h * 0.16)
      ..close();

    final centerGradient = LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: const [
        Color(0xFF60A5FA),
        Color(0xFF2563EB),
        Color(0xFF1D4ED8),
        Color(0xFF1E3A8A),
      ],
      stops: const [0.0, 0.4, 0.75, 1.0],
    );

    final centerPaint = Paint()
      ..shader = centerGradient.createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    canvas.drawShadow(centerPetalPath, const Color(0x401D4ED8), 8.0, true);
    canvas.drawPath(centerPetalPath, centerPaint);

    // Center petal gloss rim
    final centerHighlightPath = Path()
      ..moveTo(w * 0.48, h * 0.20)
      ..cubicTo(w * 0.56, h * 0.28, w * 0.62, h * 0.42, w * 0.60, h * 0.52)
      ..cubicTo(w * 0.56, h * 0.42, w * 0.50, h * 0.32, w * 0.48, h * 0.20)
      ..close();
    final centerHighlightPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.8),
          Colors.white.withValues(alpha: 0.1),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;
    canvas.drawPath(centerHighlightPath, centerHighlightPaint);

    // 3. Left / Bottom Petal (Deep rich sapphire swoosh curving around the bottom)
    final leftPetalPath = Path()
      ..moveTo(w * 0.40, h * 0.30)
      ..cubicTo(w * 0.46, h * 0.38, w * 0.50, h * 0.54, w * 0.44, h * 0.68)
      ..cubicTo(w * 0.38, h * 0.78, w * 0.28, h * 0.82, w * 0.18, h * 0.74)
      ..cubicTo(w * 0.26, h * 0.65, w * 0.30, h * 0.52, w * 0.32, h * 0.42)
      ..cubicTo(w * 0.34, h * 0.35, w * 0.37, h * 0.31, w * 0.40, h * 0.30)
      ..close();

    final leftGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: const [
        Color(0xFF3B82F6),
        Color(0xFF1D4ED8),
        Color(0xFF0F2B66),
      ],
      stops: const [0.0, 0.55, 1.0],
    );

    final leftPaint = Paint()
      ..shader = leftGradient.createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    canvas.drawShadow(leftPetalPath, const Color(0x4D0F2B66), 8.0, true);
    canvas.drawPath(leftPetalPath, leftPaint);

    // Left petal glossy edge
    final leftHighlightPath = Path()
      ..moveTo(w * 0.38, h * 0.34)
      ..cubicTo(w * 0.42, h * 0.42, w * 0.44, h * 0.55, w * 0.40, h * 0.64)
      ..cubicTo(w * 0.36, h * 0.56, w * 0.34, h * 0.45, w * 0.38, h * 0.34)
      ..close();
    final leftHighlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;
    canvas.drawPath(leftHighlightPath, leftHighlightPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Authentic brand icon widgets for social login buttons
class SocialIcons {
  SocialIcons._();

  /// Google 'G' 4-color authentic vector logo
  static Widget google({double size = 26.0}) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }

  /// Discord vector logo in signature blurple
  static Widget discord({double size = 26.0}) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _DiscordLogoPainter()),
    );
  }

  /// Facebook vector logo in signature blue
  static Widget facebook({double size = 26.0}) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _FacebookLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w / 2;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.22
      ..strokeCap = StrokeCap.butt;

    final rect = Rect.fromCircle(center: center, radius: radius * 0.78);

    // Blue (Right & Horizontal Bar)
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -math.pi / 4, math.pi / 2, false, paint);

    // Horizontal bar of the G
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(w * 0.48, h * 0.39, w * 0.98, h * 0.61),
        Radius.circular(w * 0.06),
      ),
      barPaint,
    );

    // Green (Bottom)
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, math.pi / 4, math.pi / 2, false, paint);

    // Yellow (Bottom Left)
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 3 * math.pi / 4, math.pi / 2, false, paint);

    // Red (Top)
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 5 * math.pi / 4, math.pi / 2, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DiscordLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Discord Clyde SVG path scaled to fit size
    final path = Path()
      ..moveTo(w * 0.83, h * 0.23)
      ..cubicTo(w * 0.77, h * 0.20, w * 0.70, h * 0.18, w * 0.63, h * 0.17)
      ..cubicTo(w * 0.62, h * 0.19, w * 0.61, h * 0.22, w * 0.60, h * 0.24)
      ..cubicTo(w * 0.52, h * 0.23, w * 0.44, h * 0.23, w * 0.37, h * 0.24)
      ..cubicTo(w * 0.36, h * 0.22, w * 0.35, h * 0.19, w * 0.34, h * 0.17)
      ..cubicTo(w * 0.27, h * 0.18, w * 0.20, h * 0.20, w * 0.14, h * 0.23)
      ..cubicTo(w * 0.04, h * 0.39, w * 0.01, h * 0.55, w * 0.03, h * 0.70)
      ..cubicTo(w * 0.12, h * 0.77, w * 0.20, h * 0.81, w * 0.29, h * 0.84)
      ..cubicTo(w * 0.31, h * 0.81, w * 0.33, h * 0.78, w * 0.35, h * 0.75)
      ..cubicTo(w * 0.31, h * 0.74, w * 0.28, h * 0.72, w * 0.25, h * 0.70)
      ..cubicTo(w * 0.26, h * 0.69, w * 0.27, h * 0.68, w * 0.28, h * 0.67)
      ..cubicTo(w * 0.42, h * 0.74, w * 0.58, h * 0.74, w * 0.72, h * 0.67)
      ..cubicTo(w * 0.73, h * 0.68, w * 0.74, h * 0.69, w * 0.75, h * 0.70)
      ..cubicTo(w * 0.72, h * 0.72, w * 0.69, h * 0.74, w * 0.65, h * 0.75)
      ..cubicTo(w * 0.67, h * 0.78, w * 0.69, h * 0.81, w * 0.71, h * 0.84)
      ..cubicTo(w * 0.80, h * 0.81, w * 0.88, h * 0.77, w * 0.97, h * 0.70)
      ..cubicTo(w * 0.99, h * 0.53, w * 0.94, h * 0.37, w * 0.83, h * 0.23)
      ..close();

    final paint = Paint()
      ..color = const Color(0xFF5865F2)
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, paint);

    // Left eye
    final leftEye = Path()
      ..addOval(Rect.fromCenter(
        center: Offset(w * 0.36, h * 0.52),
        width: w * 0.16,
        height: h * 0.20,
      ));
    final rightEye = Path()
      ..addOval(Rect.fromCenter(
        center: Offset(w * 0.64, h * 0.52),
        width: w * 0.16,
        height: h * 0.20,
      ));

    final eyePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawPath(leftEye, eyePaint);
    canvas.drawPath(rightEye, eyePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FacebookLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Blue background circle
    final bgPaint = Paint()
      ..color = const Color(0xFF1877F2)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w / 2, h / 2), w / 2, bgPaint);

    // White 'f'
    final fPath = Path()
      ..moveTo(w * 0.62, h * 0.40)
      ..lineTo(w * 0.53, h * 0.40)
      ..lineTo(w * 0.53, h * 0.33)
      ..cubicTo(w * 0.53, h * 0.29, w * 0.56, h * 0.26, w * 0.61, h * 0.26)
      ..lineTo(w * 0.68, h * 0.26)
      ..lineTo(w * 0.68, h * 0.16)
      ..lineTo(w * 0.58, h * 0.16)
      ..cubicTo(w * 0.47, h * 0.16, w * 0.42, h * 0.23, w * 0.42, h * 0.32)
      ..lineTo(w * 0.42, h * 0.40)
      ..lineTo(w * 0.32, h * 0.40)
      ..lineTo(w * 0.32, h * 0.52)
      ..lineTo(w * 0.42, h * 0.52)
      ..lineTo(w * 0.42, h * 0.88)
      ..lineTo(w * 0.53, h * 0.88)
      ..lineTo(w * 0.53, h * 0.52)
      ..lineTo(w * 0.62, h * 0.52)
      ..close();

    final fPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawPath(fPath, fPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

