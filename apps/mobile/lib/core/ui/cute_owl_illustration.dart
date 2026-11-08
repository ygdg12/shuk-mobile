import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme.dart';

enum CuteOwlType {
  welcome,
  community,
  chat,
  inspire,
}

/// A delightful, scalable vector-rendered cute owl character illustration
/// with micro-animations (blinking eyes, wing waving, floating bob, and themed accessory effects).
/// Tailored for Shuk's warm Obsidian (#1B1B1B) and Radiant Tangerine (#FC6E20) palette.
class CuteOwlIllustration extends StatefulWidget {
  const CuteOwlIllustration({
    super.key,
    this.type = CuteOwlType.welcome,
    this.size = 180,
    this.animated = true,
  });

  final CuteOwlType type;
  final double size;
  final bool animated;

  @override
  State<CuteOwlIllustration> createState() => _CuteOwlIllustrationState();
}

class _CuteOwlIllustrationState extends State<CuteOwlIllustration>
    with TickerProviderStateMixin {
  late final AnimationController _bobController;
  late final Animation<double> _bobAnimation;

  late final AnimationController _blinkController;
  late final Animation<double> _blinkAnimation;

  late final AnimationController _gestureController;
  late final Animation<double> _gestureAnimation;

  Timer? _blinkTimer;

  @override
  void initState() {
    super.initState();

    // 1. Floating bob animation (breathing)
    _bobController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _bobAnimation = Tween<double>(begin: -6.0, end: 6.0).animate(
      CurvedAnimation(parent: _bobController, curve: Curves.easeInOutSine),
    );

    // 2. Periodic natural eye blink animation
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _blinkAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _blinkController, curve: Curves.easeInOut),
    );

    // 3. Gesture animation (wing wave, chat bubble bob, megaphone soundwave)
    _gestureController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _gestureAnimation = Tween<double>(begin: -1.0, end: 1.0).animate(
      CurvedAnimation(parent: _gestureController, curve: Curves.easeInOutSine),
    );

    final isTest = !kIsWeb &&
        WidgetsBinding.instance.runtimeType
            .toString()
            .contains('TestWidgets');
    if (widget.animated && !isTest) {
      _bobController.repeat(reverse: true);
      _gestureController.repeat(reverse: true);
      _scheduleNextBlink();
    }
  }

  void _scheduleNextBlink() {
    if (!mounted || !widget.animated) return;
    final delayMs = 2600 + math.Random().nextInt(1800);
    _blinkTimer = Timer(Duration(milliseconds: delayMs), () async {
      if (!mounted) return;
      await _blinkController.forward();
      if (!mounted) return;
      await _blinkController.reverse();

      // Occasionally double blink
      if (mounted && math.Random().nextDouble() < 0.3) {
        _blinkTimer = Timer(const Duration(milliseconds: 120), () async {
          if (!mounted) return;
          await _blinkController.forward();
          if (!mounted) return;
          await _blinkController.reverse();
          _scheduleNextBlink();
        });
      } else {
        _scheduleNextBlink();
      }
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _bobController.dispose();
    _blinkController.dispose();
    _gestureController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _bobController,
        _blinkController,
        _gestureController,
      ]),
      builder: (context, child) {
        final bobOffset = widget.animated ? _bobAnimation.value : 0.0;
        final blinkProgress = widget.animated ? _blinkAnimation.value : 0.0;
        final gestureProgress = widget.animated ? _gestureAnimation.value : 0.0;

        return Transform.translate(
          offset: Offset(0, bobOffset),
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              size: Size(widget.size, widget.size),
              painter: _CuteOwlPainter(
                type: widget.type,
                blinkProgress: blinkProgress,
                gestureProgress: gestureProgress,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CuteOwlPainter extends CustomPainter {
  const _CuteOwlPainter({
    required this.type,
    required this.blinkProgress,
    required this.gestureProgress,
  });

  final CuteOwlType type;
  final double blinkProgress;
  final double gestureProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.52);

    // 1. Soft ambient ground shadow beneath the owl
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.07)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, h * 0.90),
        width: w * 0.58,
        height: h * 0.14,
      ),
      shadowPaint,
    );

    // 2. Specific mode accessories in background (behind owl)
    _paintBackgroundElements(canvas, size, center);

    // 3. Cute feet / talons
    _paintFeet(canvas, center, w, h);

    // 4. Plump round body
    _paintBody(canvas, center, w, h);

    // 5. Soft belly / chest feathers
    _paintBelly(canvas, center, w, h);

    // 6. Ear tufts
    _paintEarTufts(canvas, center, w, h);

    // 7. Facial disc & big cute eyes
    _paintFaceAndEyes(canvas, center, w, h);

    // 8. Cheeks and beak
    _paintCheeksAndBeak(canvas, center, w, h);

    // 9. Wings & Gestures (waving, hugging, holding phone/megaphone)
    _paintWingsAndGestures(canvas, center, w, h);

    // 10. Scarf or decorative brand collar
    _paintScarf(canvas, center, w, h);

    // 11. Foreground mode accessories (floating chat bubbles, stars, etc.)
    _paintForegroundElements(canvas, size, center);
  }

  void _paintFeet(Canvas canvas, Offset center, double w, double h) {
    final footPaint = Paint()..color = ShukColors.orange;
    final footY = center.dy + h * 0.35;

    // Left foot
    final leftFootRect = Rect.fromCenter(
      center: Offset(center.dx - w * 0.12, footY),
      width: w * 0.16,
      height: h * 0.07,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(leftFootRect, Radius.circular(w * 0.04)),
      footPaint,
    );

    // Right foot
    final rightFootRect = Rect.fromCenter(
      center: Offset(center.dx + w * 0.12, footY),
      width: w * 0.16,
      height: h * 0.07,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rightFootRect, Radius.circular(w * 0.04)),
      footPaint,
    );
  }

  void _paintBody(Canvas canvas, Offset center, double w, double h) {
    // Body gradient: warm pearl ivory to subtle soft warm sand
    final bodyRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + h * 0.03),
      width: w * 0.68,
      height: h * 0.68,
    );

    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFF9F7F2),
          Color(0xFFEDE7DC),
        ],
      ).createShader(bodyRect);

    canvas.drawOval(bodyRect, bodyPaint);

    // Subtle edge contour highlight
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = const Color(0xFFDFD7CA).withValues(alpha: 0.6);
    canvas.drawOval(bodyRect, strokePaint);
  }

  void _paintBelly(Canvas canvas, Offset center, double w, double h) {
    // Soft creamy white belly
    final bellyRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + h * 0.12),
      width: w * 0.46,
      height: h * 0.44,
    );

    final bellyPaint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFFFF7ED),
        ],
      ).createShader(bellyRect);

    canvas.drawOval(bellyRect, bellyPaint);

    // Delicate feather arc details
    final featherPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = ShukColors.orange.withValues(alpha: 0.35);

    final rowY1 = center.dy + h * 0.12;
    _drawFeatherArc(canvas, center.dx - w * 0.08, rowY1, w * 0.07, featherPaint);
    _drawFeatherArc(canvas, center.dx + w * 0.08, rowY1, w * 0.07, featherPaint);

    final rowY2 = center.dy + h * 0.20;
    _drawFeatherArc(canvas, center.dx - w * 0.12, rowY2, w * 0.07, featherPaint);
    _drawFeatherArc(canvas, center.dx, rowY2, w * 0.07, featherPaint);
    _drawFeatherArc(canvas, center.dx + w * 0.12, rowY2, w * 0.07, featherPaint);
  }

  void _drawFeatherArc(
      Canvas canvas, double x, double y, double r, Paint paint) {
    final path = Path();
    path.arcTo(
      Rect.fromCenter(center: Offset(x, y), width: r, height: r * 0.7),
      0.1,
      math.pi - 0.2,
      false,
    );
    canvas.drawPath(path, paint);
  }

  void _paintEarTufts(Canvas canvas, Offset center, double w, double h) {
    final tuftPaint = Paint()..color = const Color(0xFFF2ECE0);
    final tuftTipPaint = Paint()..color = ShukColors.orange;

    final headTopY = center.dy - h * 0.22;

    // Left tuft
    final leftPath = Path()
      ..moveTo(center.dx - w * 0.24, headTopY + h * 0.04)
      ..lineTo(center.dx - w * 0.30, headTopY - h * 0.10)
      ..lineTo(center.dx - w * 0.14, headTopY)
      ..close();
    canvas.drawPath(leftPath, tuftPaint);

    // Left tuft orange tip
    final leftTip = Path()
      ..moveTo(center.dx - w * 0.28, headTopY - h * 0.05)
      ..lineTo(center.dx - w * 0.30, headTopY - h * 0.10)
      ..lineTo(center.dx - w * 0.20, headTopY - h * 0.03)
      ..close();
    canvas.drawPath(leftTip, tuftTipPaint);

    // Right tuft
    final rightPath = Path()
      ..moveTo(center.dx + w * 0.24, headTopY + h * 0.04)
      ..lineTo(center.dx + w * 0.30, headTopY - h * 0.10)
      ..lineTo(center.dx + w * 0.14, headTopY)
      ..close();
    canvas.drawPath(rightPath, tuftPaint);

    // Right tuft orange tip
    final rightTip = Path()
      ..moveTo(center.dx + w * 0.28, headTopY - h * 0.05)
      ..lineTo(center.dx + w * 0.30, headTopY - h * 0.10)
      ..lineTo(center.dx + w * 0.20, headTopY - h * 0.03)
      ..close();
    canvas.drawPath(rightTip, tuftTipPaint);
  }

  void _paintFaceAndEyes(Canvas canvas, Offset center, double w, double h) {
    final faceY = center.dy - h * 0.07;
    final eyeSpacing = w * 0.15;
    final eyeRadius = w * 0.13;

    // 1. Warm facial mask circles (outer cream discs)
    final maskPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(center.dx - eyeSpacing, faceY), eyeRadius * 1.15, maskPaint);
    canvas.drawCircle(Offset(center.dx + eyeSpacing, faceY), eyeRadius * 1.15, maskPaint);

    // Outer subtle warm peach ring
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0xFFFFE7D0);
    canvas.drawCircle(Offset(center.dx - eyeSpacing, faceY), eyeRadius * 1.15, ringPaint);
    canvas.drawCircle(Offset(center.dx + eyeSpacing, faceY), eyeRadius * 1.15, ringPaint);

    // 2. Big sparkling eyes
    _paintSingleEye(canvas, Offset(center.dx - eyeSpacing, faceY), eyeRadius);
    _paintSingleEye(canvas, Offset(center.dx + eyeSpacing, faceY), eyeRadius);
  }

  void _paintSingleEye(Canvas canvas, Offset eyeCenter, double radius) {
    final canvasSave = canvas.getSaveCount();
    canvas.save();

    // Clip to eye circle
    final eyeRect = Rect.fromCircle(center: eyeCenter, radius: radius);
    canvas.clipRRect(RRect.fromRectAndRadius(eyeRect, Radius.circular(radius)));

    // Deep obsidian iris with amber gradient ring
    final irisPaint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0xFF1B1B1B),
          Color(0xFF2A2A2A),
          Color(0xFFFC6E20),
        ],
        stops: [0.0, 0.75, 1.0],
      ).createShader(eyeRect);
    canvas.drawCircle(eyeCenter, radius, irisPaint);

    // Sparkling specular lights (Disney/Pixar style catch-lights)
    final glintPaint = Paint()..color = Colors.white;
    canvas.drawCircle(
      Offset(eyeCenter.dx - radius * 0.28, eyeCenter.dy - radius * 0.28),
      radius * 0.34,
      glintPaint,
    );
    canvas.drawCircle(
      Offset(eyeCenter.dx + radius * 0.32, eyeCenter.dy + radius * 0.30),
      radius * 0.14,
      glintPaint,
    );

    // Eyelid blinking animation
    if (blinkProgress > 0.0) {
      final lidHeight = radius * 2.2 * blinkProgress;
      final lidPaint = Paint()..color = const Color(0xFFF9F7F2);
      canvas.drawRect(
        Rect.fromLTRB(
          eyeCenter.dx - radius - 2,
          eyeCenter.dy - radius - 2,
          eyeCenter.dx + radius + 2,
          eyeCenter.dy - radius + lidHeight,
        ),
        lidPaint,
      );

      // Eyelash contour line
      final lashPaint = Paint()
        ..color = const Color(0xFF323232)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(eyeCenter.dx - radius * 0.8, eyeCenter.dy - radius + lidHeight),
        Offset(eyeCenter.dx + radius * 0.8, eyeCenter.dy - radius + lidHeight),
        lashPaint,
      );
    }

    canvas.restoreToCount(canvasSave);
  }

  void _paintCheeksAndBeak(Canvas canvas, Offset center, double w, double h) {
    final faceY = center.dy - h * 0.07;

    // Rosy blushing cheeks
    final cheekPaint = Paint()
      ..color = const Color(0xFFFFB38A).withValues(alpha: 0.55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx - w * 0.24, faceY + h * 0.09),
        width: w * 0.12,
        height: h * 0.06,
      ),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx + w * 0.24, faceY + h * 0.09),
        width: w * 0.12,
        height: h * 0.06,
      ),
      cheekPaint,
    );

    // Cute triangular beak in vibrant orange (#FC6E20)
    final beakY = faceY + h * 0.04;
    final beakPath = Path()
      ..moveTo(center.dx - w * 0.055, beakY)
      ..quadraticBezierTo(center.dx, beakY - h * 0.015, center.dx + w * 0.055, beakY)
      ..lineTo(center.dx, beakY + h * 0.065)
      ..close();

    final beakPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFF8533),
          ShukColors.orange,
        ],
      ).createShader(Rect.fromCenter(
        center: Offset(center.dx, beakY + h * 0.02),
        width: w * 0.12,
        height: h * 0.08,
      ));

    canvas.drawPath(beakPath, beakPaint);

    // Little white highlight on beak tip
    final beakGlint = Paint()..color = Colors.white.withValues(alpha: 0.7);
    canvas.drawCircle(
      Offset(center.dx - w * 0.012, beakY + h * 0.018),
      w * 0.012,
      beakGlint,
    );
  }

  void _paintScarf(Canvas canvas, Offset center, double w, double h) {
    final scarfY = center.dy + h * 0.06;

    // Warm radiant orange scarf band with round corners
    final scarfRect = Rect.fromCenter(
      center: Offset(center.dx, scarfY),
      width: w * 0.46,
      height: h * 0.09,
    );

    final scarfPaint = Paint()..color = ShukColors.orange;
    canvas.drawRRect(
      RRect.fromRectAndRadius(scarfRect, Radius.circular(w * 0.04)),
      scarfPaint,
    );

    // Scarf knot & hanging tail with cream stripes
    final tailPath = Path()
      ..moveTo(center.dx + w * 0.08, scarfY)
      ..lineTo(center.dx + w * 0.18, scarfY + h * 0.14)
      ..lineTo(center.dx + w * 0.10, scarfY + h * 0.15)
      ..lineTo(center.dx + w * 0.03, scarfY + h * 0.03)
      ..close();
    canvas.drawPath(tailPath, scarfPaint);

    // Scarf knit stripe details
    final stripePaint = Paint()
      ..color = const Color(0xFFFFE7D0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(center.dx - w * 0.14, scarfY - h * 0.025),
      Offset(center.dx - w * 0.14, scarfY + h * 0.025),
      stripePaint,
    );
    canvas.drawLine(
      Offset(center.dx, scarfY - h * 0.025),
      Offset(center.dx, scarfY + h * 0.025),
      stripePaint,
    );
    canvas.drawLine(
      Offset(center.dx + w * 0.09, scarfY + h * 0.08),
      Offset(center.dx + w * 0.16, scarfY + h * 0.10),
      stripePaint,
    );
  }

  void _paintWingsAndGestures(Canvas canvas, Offset center, double w, double h) {
    final wingPaint = Paint()..color = const Color(0xFFE5DDD0);
    final wingEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = const Color(0xFFD4C9BA);

    final leftWingY = center.dy + h * 0.14;

    switch (type) {
      case CuteOwlType.welcome:
        // Left wing at side
        final leftWing = Path()
          ..moveTo(center.dx - w * 0.28, leftWingY - h * 0.10)
          ..quadraticBezierTo(
            center.dx - w * 0.42,
            leftWingY,
            center.dx - w * 0.26,
            leftWingY + h * 0.14,
          )
          ..quadraticBezierTo(
            center.dx - w * 0.22,
            leftWingY + h * 0.02,
            center.dx - w * 0.28,
            leftWingY - h * 0.10,
          );
        canvas.drawPath(leftWing, wingPaint);
        canvas.drawPath(leftWing, wingEdge);

        // Right wing raised and waving!
        final waveAngle = (gestureProgress * 0.22); // oscillates ±12.6 degrees
        final rightWingPivot = Offset(center.dx + w * 0.26, center.dy + h * 0.04);

        canvas.save();
        canvas.translate(rightWingPivot.dx, rightWingPivot.dy);
        canvas.rotate(waveAngle - 0.35); // base upright wave angle

        final wavingWing = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(w * 0.14, -h * 0.14, w * 0.18, -h * 0.22)
          ..quadraticBezierTo(w * 0.10, -h * 0.26, w * 0.04, -h * 0.16)
          ..quadraticBezierTo(-w * 0.02, -h * 0.06, 0, 0);
        canvas.drawPath(wavingWing, wingPaint);
        canvas.drawPath(wavingWing, wingEdge);

        // Friendly wave sparkle near hand
        final starPaint = Paint()..color = ShukColors.orange;
        _drawFourPointStar(canvas, Offset(w * 0.22, -h * 0.25), w * 0.05, starPaint);

        canvas.restore();
        break;

      case CuteOwlType.community:
        // Both wings spread wide in an embracing welcome
        final wingSpread = gestureProgress * 0.04;

        // Left wing spread
        final leftSpread = Path()
          ..moveTo(center.dx - w * 0.24, center.dy)
          ..quadraticBezierTo(
            center.dx - w * 0.44 - wingSpread * w,
            center.dy - h * 0.06,
            center.dx - w * 0.46 - wingSpread * w,
            center.dy + h * 0.08,
          )
          ..quadraticBezierTo(
            center.dx - w * 0.34,
            center.dy + h * 0.16,
            center.dx - w * 0.20,
            center.dy + h * 0.15,
          )
          ..close();
        canvas.drawPath(leftSpread, wingPaint);
        canvas.drawPath(leftSpread, wingEdge);

        // Right wing spread
        final rightSpread = Path()
          ..moveTo(center.dx + w * 0.24, center.dy)
          ..quadraticBezierTo(
            center.dx + w * 0.44 + wingSpread * w,
            center.dy - h * 0.06,
            center.dx + w * 0.46 + wingSpread * w,
            center.dy + h * 0.08,
          )
          ..quadraticBezierTo(
            center.dx + w * 0.34,
            center.dy + h * 0.16,
            center.dx + w * 0.20,
            center.dy + h * 0.15,
          )
          ..close();
        canvas.drawPath(rightSpread, wingPaint);
        canvas.drawPath(rightSpread, wingEdge);
        break;

      case CuteOwlType.chat:
        // Left wing holding mini smartphone
        final leftWingChat = Path()
          ..moveTo(center.dx - w * 0.24, center.dy + h * 0.02)
          ..quadraticBezierTo(
            center.dx - w * 0.36,
            center.dy + h * 0.10,
            center.dx - w * 0.18,
            center.dy + h * 0.20,
          )
          ..close();
        canvas.drawPath(leftWingChat, wingPaint);

        // Right wing resting near hip
        final rightWingChat = Path()
          ..moveTo(center.dx + w * 0.26, center.dy + h * 0.04)
          ..quadraticBezierTo(
            center.dx + w * 0.38,
            center.dy + h * 0.14,
            center.dx + w * 0.24,
            center.dy + h * 0.22,
          )
          ..close();
        canvas.drawPath(rightWingChat, wingPaint);

        // Cute mini smartphone in wing
        final phoneRect = Rect.fromCenter(
          center: Offset(center.dx - w * 0.22, center.dy + h * 0.15),
          width: w * 0.11,
          height: h * 0.16,
        );
        final phonePaint = Paint()..color = const Color(0xFF1B1B1B);
        canvas.drawRRect(
          RRect.fromRectAndRadius(phoneRect, Radius.circular(w * 0.02)),
          phonePaint,
        );
        final screenPaint = Paint()..color = ShukColors.orange;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(phoneRect.center.dx, phoneRect.center.dy - 2),
              width: w * 0.08,
              height: h * 0.11,
            ),
            Radius.circular(w * 0.015),
          ),
          screenPaint,
        );
        break;

      case CuteOwlType.inspire:
        // Left wing resting
        final leftWingInspire = Path()
          ..moveTo(center.dx - w * 0.26, center.dy + h * 0.04)
          ..quadraticBezierTo(
            center.dx - w * 0.38,
            center.dy + h * 0.16,
            center.dx - w * 0.22,
            center.dy + h * 0.22,
          )
          ..close();
        canvas.drawPath(leftWingInspire, wingPaint);

        // Right wing holding megaphone forward
        final rightWingInspire = Path()
          ..moveTo(center.dx + w * 0.22, center.dy + h * 0.05)
          ..quadraticBezierTo(
            center.dx + w * 0.38,
            center.dy - h * 0.02,
            center.dx + w * 0.32,
            center.dy + h * 0.14,
          )
          ..close();
        canvas.drawPath(rightWingInspire, wingPaint);
        break;
    }
  }

  void _paintBackgroundElements(Canvas canvas, Size size, Offset center) {
    final w = size.width;
    final h = size.height;

    if (type == CuteOwlType.chat) {
      // Sleek headphones band behind head
      final headBandPaint = Paint()
        ..color = const Color(0xFF323232)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.038
        ..strokeCap = StrokeCap.round;

      final headBandPath = Path();
      headBandPath.arcTo(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy - h * 0.18),
          width: w * 0.62,
          height: h * 0.44,
        ),
        math.pi * 1.05,
        math.pi * 0.90,
        false,
      );
      canvas.drawPath(headBandPath, headBandPaint);

      // Left and right orange ear-cushions
      final earCupPaint = Paint()..color = ShukColors.orange;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx - w * 0.31, center.dy - h * 0.11),
            width: w * 0.08,
            height: h * 0.16,
          ),
          Radius.circular(w * 0.03),
        ),
        earCupPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx + w * 0.31, center.dy - h * 0.11),
            width: w * 0.08,
            height: h * 0.16,
          ),
          Radius.circular(w * 0.03),
        ),
        earCupPaint,
      );
    } else if (type == CuteOwlType.community) {
      // Little baby owl friend perched on the left side
      final friendCenter = Offset(center.dx - w * 0.34, center.dy + h * 0.22);
      final friendW = w * 0.32;
      final friendH = h * 0.32;

      // Baby owl body
      final babyPaint = Paint()..color = const Color(0xFFE2DCD1);
      canvas.drawOval(
        Rect.fromCenter(
          center: friendCenter,
          width: friendW * 0.70,
          height: friendH * 0.75,
        ),
        babyPaint,
      );

      // Baby owl eyes
      final babyEyePaint = Paint()..color = const Color(0xFF1B1B1B);
      canvas.drawCircle(
        Offset(friendCenter.dx - friendW * 0.12, friendCenter.dy - friendH * 0.08),
        friendW * 0.09,
        babyEyePaint,
      );
      canvas.drawCircle(
        Offset(friendCenter.dx + friendW * 0.10, friendCenter.dy - friendH * 0.08),
        friendW * 0.09,
        babyEyePaint,
      );

      // Baby eye gleams
      final whitePaint = Paint()..color = Colors.white;
      canvas.drawCircle(
        Offset(friendCenter.dx - friendW * 0.15, friendCenter.dy - friendH * 0.11),
        friendW * 0.035,
        whitePaint,
      );
      canvas.drawCircle(
        Offset(friendCenter.dx + friendW * 0.07, friendCenter.dy - friendH * 0.11),
        friendW * 0.035,
        whitePaint,
      );

      // Baby owl orange beak
      final babyBeak = Path()
        ..moveTo(friendCenter.dx - friendW * 0.05, friendCenter.dy)
        ..lineTo(friendCenter.dx + friendW * 0.05, friendCenter.dy)
        ..lineTo(friendCenter.dx, friendCenter.dy + friendH * 0.08)
        ..close();
      canvas.drawPath(babyBeak, Paint()..color = ShukColors.orange);
    }
  }

  void _paintForegroundElements(Canvas canvas, Size size, Offset center) {
    final w = size.width;
    final h = size.height;

    if (type == CuteOwlType.welcome) {
      // Warm floating greeting heart / star
      final starBob = gestureProgress * 4.0;
      final starPaint = Paint()..color = ShukColors.orange;
      _drawHeart(
        canvas,
        Offset(center.dx + w * 0.34, center.dy - h * 0.28 + starBob),
        w * 0.09,
        starPaint,
      );

      // Soft little sparkle on left
      final leftSparkle = Paint()..color = const Color(0xFFFFB38A);
      _drawFourPointStar(
        canvas,
        Offset(center.dx - w * 0.34, center.dy - h * 0.16 - starBob),
        w * 0.045,
        leftSparkle,
      );
    } else if (type == CuteOwlType.community) {
      // Interconnected glowing hearts & connection arcs above
      final heartBob = gestureProgress * 5.0;

      // Center glowing heart
      _drawHeart(
        canvas,
        Offset(center.dx, center.dy - h * 0.32 + heartBob),
        w * 0.13,
        Paint()..color = ShukColors.orange,
      );

      // Connection dots & lines
      final linePaint = Paint()
        ..color = ShukColors.orange.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      canvas.drawLine(
        Offset(center.dx - w * 0.24, center.dy - h * 0.24),
        Offset(center.dx - w * 0.07, center.dy - h * 0.30 + heartBob),
        linePaint,
      );
      canvas.drawLine(
        Offset(center.dx + w * 0.24, center.dy - h * 0.24),
        Offset(center.dx + w * 0.07, center.dy - h * 0.30 + heartBob),
        linePaint,
      );

      _drawFourPointStar(
        canvas,
        Offset(center.dx + w * 0.30, center.dy - h * 0.24 - heartBob),
        w * 0.05,
        Paint()..color = const Color(0xFFFFD1B3),
      );
    } else if (type == CuteOwlType.chat) {
      // Animated speech bubbles popping out
      final bubbleBob = gestureProgress * 6.0;

      // Upper Right Orange Chat Bubble
      final bubbleRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx + w * 0.28, center.dy - h * 0.28 + bubbleBob),
          width: w * 0.32,
          height: h * 0.16,
        ),
        Radius.circular(w * 0.07),
      );

      // Shadow
      canvas.drawRRect(
        bubbleRect,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.08)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );

      // Orange bubble fill
      canvas.drawRRect(bubbleRect, Paint()..color = ShukColors.orange);

      // Three animated dots inside bubble
      final dotPaint = Paint()..color = Colors.white;
      final dotCenter = Offset(center.dx + w * 0.28, center.dy - h * 0.28 + bubbleBob);
      canvas.drawCircle(Offset(dotCenter.dx - w * 0.07, dotCenter.dy), w * 0.02, dotPaint);
      canvas.drawCircle(Offset(dotCenter.dx, dotCenter.dy), w * 0.025, dotPaint);
      canvas.drawCircle(Offset(dotCenter.dx + w * 0.07, dotCenter.dy), w * 0.02, dotPaint);

      // Tail on bubble
      final tail = Path()
        ..moveTo(dotCenter.dx - w * 0.08, dotCenter.dy + h * 0.08)
        ..lineTo(dotCenter.dx - w * 0.02, dotCenter.dy + h * 0.12)
        ..lineTo(dotCenter.dx, dotCenter.dy + h * 0.08)
        ..close();
      canvas.drawPath(tail, Paint()..color = ShukColors.orange);

      // Left mini heart bubble
      _drawHeart(
        canvas,
        Offset(center.dx - w * 0.32, center.dy - h * 0.20 - bubbleBob),
        w * 0.08,
        Paint()..color = const Color(0xFFFFB38A),
      );
    } else if (type == CuteOwlType.inspire) {
      // Megaphone held in right wing
      final megaPivot = Offset(center.dx + w * 0.26, center.dy + h * 0.02);

      final hornPath = Path()
        ..moveTo(megaPivot.dx, megaPivot.dy)
        ..lineTo(megaPivot.dx + w * 0.14, megaPivot.dy - h * 0.10)
        ..lineTo(megaPivot.dx + w * 0.14, megaPivot.dy + h * 0.10)
        ..close();

      canvas.drawPath(hornPath, Paint()..color = ShukColors.orange);

      // Megaphone bell ring
      final bellRect = Rect.fromCenter(
        center: Offset(megaPivot.dx + w * 0.14, megaPivot.dy),
        width: w * 0.04,
        height: h * 0.20,
      );
      canvas.drawOval(bellRect, Paint()..color = const Color(0xFF1B1B1B));

      // Soundwaves pulsing from megaphone
      final waveBob = (gestureProgress + 1.0) * 0.5; // 0.0 to 1.0
      final wavePaint = Paint()
        ..color = ShukColors.orange.withValues(alpha: 0.8 - waveBob * 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;

      final wave1 = Path();
      wave1.arcTo(
        Rect.fromCenter(
          center: Offset(megaPivot.dx + w * 0.16, megaPivot.dy),
          width: w * (0.10 + waveBob * 0.08),
          height: h * (0.16 + waveBob * 0.10),
        ),
        -math.pi * 0.35,
        math.pi * 0.70,
        false,
      );
      canvas.drawPath(wave1, wavePaint);

      // Confetti & stars celebrating
      _drawFourPointStar(
        canvas,
        Offset(center.dx + w * 0.34, center.dy - h * 0.22 - gestureProgress * 4),
        w * 0.065,
        Paint()..color = const Color(0xFFFFD1B3),
      );
      _drawFourPointStar(
        canvas,
        Offset(center.dx - w * 0.30, center.dy - h * 0.26 + gestureProgress * 4),
        w * 0.055,
        Paint()..color = ShukColors.orange,
      );

      // Celebration confetti dots
      canvas.drawCircle(
        Offset(center.dx + w * 0.24, center.dy - h * 0.32),
        w * 0.016,
        Paint()..color = ShukColors.orange,
      );
      canvas.drawCircle(
        Offset(center.dx - w * 0.20, center.dy - h * 0.30),
        w * 0.018,
        Paint()..color = const Color(0xFFFFE7D0),
      );
    }
  }

  void _drawFourPointStar(
      Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path();
    final step = math.pi / 4;
    for (int i = 0; i < 8; i++) {
      final r = (i % 2 == 0) ? radius : radius * 0.38;
      final angle = i * step - math.pi / 2;
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawHeart(Canvas canvas, Offset center, double size, Paint paint) {
    final path = Path();
    final w = size;
    final h = size;

    path.moveTo(center.dx, center.dy + h * 0.35);
    path.cubicTo(
      center.dx - w * 0.65,
      center.dy - h * 0.15,
      center.dx - w * 0.45,
      center.dy - h * 0.60,
      center.dx,
      center.dy - h * 0.25,
    );
    path.cubicTo(
      center.dx + w * 0.45,
      center.dy - h * 0.60,
      center.dx + w * 0.65,
      center.dy - h * 0.15,
      center.dx,
      center.dy + h * 0.35,
    );
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CuteOwlPainter oldDelegate) {
    return oldDelegate.type != type ||
        oldDelegate.blinkProgress != blinkProgress ||
        oldDelegate.gestureProgress != gestureProgress;
  }
}
