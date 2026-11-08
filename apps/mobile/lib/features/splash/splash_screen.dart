import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/token_store.dart';
import '../auth/session.dart';

/// Animated Splash Screen for Shuk:
/// - Background in Deep Obsidian (#1B1B1B) with warm ambient gradient
/// - Staggered entrance: logo scale-up, glowing ring, brush underline sweep
/// - Tagline reveal in warm cream (#FFE7D0) with smooth tracking
/// - Automatic route resolution to Onboarding, Login, or Home
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _swoopProgress;
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _taglineSlide;
  late final Animation<double> _glowPulse;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    // Staggered animation curve intervals
    _logoScale = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOutBack),
    );

    _logoOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.35, curve: Curves.easeIn),
    );

    _swoopProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 0.65, curve: Curves.easeInOutCubic),
    );

    _taglineOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.5, 0.8, curve: Curves.easeOut),
    );

    _taglineSlide = Tween<double>(begin: 18.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.5, 0.8, curve: Curves.easeOutCubic),
      ),
    );

    _glowPulse = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.3, 1.0, curve: Curves.easeInOut),
      ),
    );

    _controller.forward();
    _navigateNext();
  }

  Future<void> _navigateNext() async {
    // Wait for splash animations and session restore
    await Future.wait([
      Future.delayed(const Duration(milliseconds: 2700)),
      ref.read(sessionProvider.notifier).restored,
    ]);

    if (!mounted) return;

    final session = ref.read(sessionProvider);
    if (session.isRegistered) {
      context.go('/home');
      return;
    }

    final hasSeenOnboarding =
        await secureStorage.read(key: 'has_seen_onboarding') == 'true';

    if (!mounted) return;

    if (!hasSeenOnboarding) {
      context.go('/onboarding');
    } else {
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: ShukColors.dark,
      body: Stack(
        children: [
          // Ambient warm glow behind the logo
          AnimatedBuilder(
            animation: _glowPulse,
            builder: (context, _) {
              return Center(
                child: Container(
                  width: size.width * 0.85 * _glowPulse.value,
                  height: size.width * 0.85 * _glowPulse.value,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        ShukColors.orange.withValues(alpha: 0.22),
                        ShukColors.orange.withValues(alpha: 0.06),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              );
            },
          ),

          // Decorative geometric subtle ambient rings
          Positioned(
            top: -size.width * 0.3,
            right: -size.width * 0.2,
            child: Container(
              width: size.width * 0.8,
              height: size.width * 0.8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ShukColors.charcoal.withValues(alpha: 0.35),
                  width: 1.5,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -size.width * 0.4,
            left: -size.width * 0.3,
            child: Container(
              width: size.width * 0.9,
              height: size.width * 0.9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ShukColors.charcoal.withValues(alpha: 0.25),
                  width: 1.5,
                ),
              ),
            ),
          ),

          // Main Center Content
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Animated Logo
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _logoScale.value,
                      child: Opacity(
                        opacity: _logoOpacity.value,
                        child: child,
                      ),
                    );
                  },
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 320),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Image.asset(
                      'assets/images/shuk_logo.png',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          _buildFallbackAnimatedLogo(),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                // Tagline with letter spacing and slide-up
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(0, _taglineSlide.value),
                      child: Opacity(
                        opacity: _taglineOpacity.value,
                        child: child,
                      ),
                    );
                  },
                  child: Text(
                    'CONNECT • SHARE • BELONG',
                    style: TextStyle(
                      color: ShukColors.cream.withValues(alpha: 0.85),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 4.5,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom loading pulse dots
          Positioned(
            bottom: 48,
            left: 0,
            right: 0,
            child: AnimatedBuilder(
              animation: _taglineOpacity,
              builder: (context, _) {
                return Opacity(
                  opacity: _taglineOpacity.value,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildPulsingDot(0),
                      const SizedBox(width: 8),
                      _buildPulsingDot(1),
                      const SizedBox(width: 8),
                      _buildPulsingDot(2),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackAnimatedLogo() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Shuk',
          style: TextStyle(
            fontSize: 72,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            color: ShukColors.cream,
            letterSpacing: -2,
          ),
        ),
        const SizedBox(height: 6),
        AnimatedBuilder(
          animation: _swoopProgress,
          builder: (context, _) {
            return CustomPaint(
              size: const Size(180, 16),
              painter: _AnimatedSwoopPainter(
                color: ShukColors.orange,
                progress: _swoopProgress.value,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildPulsingDot(int index) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final cycle = (_controller.value * 3 - index * 0.3) % 1.0;
        final size = 5.0 + 3.0 * (1.0 - (cycle - 0.5).abs() * 2);
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: index == 1
                ? ShukColors.orange
                : ShukColors.cream.withValues(alpha: 0.5),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }
}

class _AnimatedSwoopPainter extends CustomPainter {
  const _AnimatedSwoopPainter({
    required this.color,
    required this.progress,
  });

  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path();
    final w = size.width * progress.clamp(0.0, 1.0);
    final h = size.height;

    path.moveTo(0, h * 0.85);
    path.quadraticBezierTo(w * 0.45, 0, w, h * 0.35);
    path.quadraticBezierTo(w * 0.45, h * 0.6, 0, h * 0.85);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _AnimatedSwoopPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
