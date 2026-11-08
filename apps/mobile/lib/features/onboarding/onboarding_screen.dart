import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/token_store.dart';
import '../../core/ui/owl_animation_view.dart';

/// Model representing each onboarding slide
class OnboardingData {
  const OnboardingData({
    required this.tag,
    required this.titlePrefix,
    required this.titleHighlight,
    this.titleSuffix = '',
    required this.subtitle,
    required this.imageAsset,
    required this.isDark,
    this.badges = const [],
  });

  final String tag;
  final String titlePrefix;
  final String titleHighlight;
  final String titleSuffix;
  final String subtitle;
  final String imageAsset;
  final bool isDark;
  final List<IconData> badges;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  late final PageController _pageController;
  int _currentPage = 0;
  double _pageScrollProgress = 0.0;

  // Floating bob animation for the mascot illustration
  late final AnimationController _floatController;
  late final Animation<double> _floatAnimation;

  // Button bounce animation for tactile feedback
  late final AnimationController _buttonBounceController;
  late final Animation<double> _buttonBounceAnimation;

  final List<OnboardingData> _pages = const [
    // Slide 1: Your Ideas Have a Home
    OnboardingData(
      tag: 'WELCOME',
      titlePrefix: 'Your Ideas\nHave a ',
      titleHighlight: 'Home',
      subtitle:
          'Share your thoughts, stories,\nand ideas — anytime, anywhere.\nWe\'re here for you.',
      imageAsset: 'assets/images/onboarding_ideas.png',
      isDark: false,
      badges: [Icons.auto_awesome_rounded, Icons.favorite_rounded],
    ),
    // Slide 2: Connect & Be Heard
    OnboardingData(
      tag: 'COMMUNITY',
      titlePrefix: 'Connect &\n',
      titleHighlight: 'Be Heard',
      subtitle:
          'Join a community of real people.\nShare, support, and grow\ntogether.',
      imageAsset: 'assets/images/onboarding_connect.png',
      isDark: true,
      badges: [Icons.forum_rounded, Icons.people_alt_rounded],
    ),
    // Slide 3: Grow Together
    OnboardingData(
      tag: 'GROWTH',
      titlePrefix: 'Grow ',
      titleHighlight: 'Together',
      subtitle:
          'Discover new perspectives,\nfind your people, and be part\nof something bigger.',
      imageAsset: 'assets/images/onboarding_grow.png',
      isDark: false,
      badges: [Icons.trending_up_rounded, Icons.eco_rounded],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _pageController.addListener(_onScroll);

    // Floating micro-animation
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: -6.0, end: 6.0).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOutSine),
    );

    // Button press bounce
    _buttonBounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      lowerBound: 0.95,
      upperBound: 1.0,
      value: 1.0,
    );
    _buttonBounceAnimation = CurvedAnimation(
      parent: _buttonBounceController,
      curve: Curves.easeInOut,
    );
  }

  void _onScroll() {
    if (!_pageController.hasClients) return;
    setState(() {
      _pageScrollProgress = _pageController.page ?? _currentPage.toDouble();
    });
  }

  @override
  void dispose() {
    _pageController.removeListener(_onScroll);
    _pageController.dispose();
    _floatController.dispose();
    _buttonBounceController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    await secureStorage.write(key: 'has_seen_onboarding', value: 'true');
    if (!mounted) return;
    context.go('/login');
  }

  void _onNext() {
    HapticFeedback.lightImpact();
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  /// Interpolate background color smoothly during swipe gestures
  Color _getInterpolatedBackgroundColor() {
    const lightColor = Color(0xFFF9F7F5);
    const darkColor = Color(0xFF131416);

    if (_pageScrollProgress <= 1.0) {
      final t = _pageScrollProgress.clamp(0.0, 1.0);
      return Color.lerp(lightColor, darkColor, t)!;
    } else {
      final t = (_pageScrollProgress - 1.0).clamp(0.0, 1.0);
      return Color.lerp(darkColor, lightColor, t)!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _currentPage == _pages.length - 1;
    final isDark = _currentPage == 1;
    final backgroundColor = _getInterpolatedBackgroundColor();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: Stack(
          children: [
            // Ambient backdrop accents
            Positioned.fill(child: _buildBackdrop(isDark)),

            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Column(
                    children: [
                      // Top Navigation Bar (Brand + step + Skip)
                      _buildTopBar(isDark, isLastPage),

                      // Carousel content
                      Expanded(
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: _pages.length,
                          onPageChanged: (index) {
                            setState(() => _currentPage = index);
                          },
                          itemBuilder: (context, index) {
                            return _buildSlide(
                              _pages[index],
                              constraints.maxHeight,
                              index,
                            );
                          },
                        ),
                      ),

                      // Indicator Dots
                      _buildIndicatorDots(isDark),

                      const SizedBox(height: 24),

                      // Primary Pill Action Button
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: _buildCtaButton(isLastPage),
                      ),

                      const SizedBox(height: 20),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Soft ambient glows that drift with the carousel
  Widget _buildBackdrop(bool isDark) {
    final t = _pageScrollProgress.clamp(0.0, 2.0);

    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -150 + t * 12,
            left: -110 + t * 16,
            child: _glowBlob(
              350,
              ShukColors.orange.withValues(alpha: isDark ? 0.16 : 0.11),
            ),
          ),
          Positioned(
            bottom: -170,
            right: -130 + t * 12,
            child: _glowBlob(
              380,
              isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : const Color(0xFFFFD9BE).withValues(alpha: 0.5),
            ),
          ),
          Positioned(
            top: 170,
            right: -54,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ShukColors.orange.withValues(
                    alpha: isDark ? 0.10 : 0.16,
                  ),
                  width: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glowBlob(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0.0)],
          stops: const [0.0, 1.0],
        ),
      ),
    );
  }

  /// Top app bar with brand mark, step counter and Skip action
  Widget _buildTopBar(bool isDark, bool isLastPage) {
    final ink = isDark ? Colors.white : ShukColors.ink;
    final muted = isDark ? const Color(0xFFA1A7B3) : ShukColors.inkMuted;
    final chipBg = isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white;
    final chipBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : ShukColors.line;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
      child: Row(
        children: [
          // Brand mark
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(
                colors: [ShukColors.orange, ShukColors.brandDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: ShukColors.orange.withValues(alpha: 0.32),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Text(
              'S',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                height: 1.0,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'shuk',
            style: TextStyle(
              color: ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const Spacer(),

          // Step counter chip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: chipBg,
              borderRadius: ShukRadius.pill,
              border: Border.all(color: chipBorder),
            ),
            child: Text(
              '${(_currentPage + 1).toString().padLeft(2, '0')} / '
              '${_pages.length.toString().padLeft(2, '0')}',
              style: TextStyle(
                color: muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(width: 6),

          // Skip action
          if (!isLastPage)
            TextButton(
              onPressed: _completeOnboarding,
              style: TextButton.styleFrom(
                foregroundColor: muted,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: const RoundedRectangleBorder(
                  borderRadius: ShukRadius.pill,
                ),
              ),
              child: const Text(
                'Skip',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
            )
          else
            const SizedBox(width: 4),
        ],
      ),
    );
  }

  /// Slide content builder
  Widget _buildSlide(OnboardingData data, double totalHeight, int index) {
    // Dynamic sizing based on viewport height to prevent overflow
    final illustrationHeight = (totalHeight * 0.40).clamp(200.0, 300.0);

    // Subtle parallax fade as pages move
    final page = _pageController.hasClients
        ? (_pageController.page ?? _currentPage.toDouble())
        : _currentPage.toDouble();
    final delta = (page - index).clamp(-1.0, 1.0);
    final eased = Curves.easeOutCubic.transform(delta.abs());

    return Opacity(
      opacity: (1 - eased * 0.45).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, eased * 24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(flex: 1),

              // Illustration with backdrop card & micro-floating animation
              SizedBox(
                height: illustrationHeight,
                child: AnimatedBuilder(
                  animation: _floatAnimation,
                  builder: (context, _) {
                    return Transform.translate(
                      offset: Offset(0, _floatAnimation.value),
                      child: _buildIllustration(
                        data,
                        illustrationHeight,
                        _floatAnimation.value,
                        index,
                      ),
                    );
                  },
                ),
              ),

              const Spacer(flex: 1),

              // Eyebrow tag
              _buildTag(data),

              const SizedBox(height: 16),

              // Title with vibrant brand highlight
              Text.rich(
                TextSpan(
                  style: TextStyle(
                    color: data.isDark ? Colors.white : const Color(0xFF1B1B1F),
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    height: 1.18,
                  ),
                  children: [
                    TextSpan(text: data.titlePrefix),
                    TextSpan(
                      text: data.titleHighlight,
                      style: const TextStyle(color: ShukColors.orange),
                    ),
                    if (data.titleSuffix.isNotEmpty)
                      TextSpan(text: data.titleSuffix),
                  ],
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 14),

              // Subtitle description
              Text(
                data.subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: data.isDark
                      ? const Color(0xFFA1A7B3)
                      : const Color(0xFF555962),
                  fontSize: 14.5,
                  fontWeight: FontWeight.w400,
                  height: 1.5,
                ),
              ),

              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTag(OnboardingData data) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: ShukColors.orange.withValues(alpha: data.isDark ? 0.16 : 0.10),
        borderRadius: ShukRadius.pill,
        border: Border.all(
          color: ShukColors.orange.withValues(alpha: 0.20),
        ),
      ),
      child: Text(
        data.tag,
        style: const TextStyle(
          color: ShukColors.orange,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  /// Illustration container with layered card, halo and floating accents
  Widget _buildIllustration(
    OnboardingData data,
    double height,
    double floatValue,
    int index,
  ) {
    final cardSize = height * 0.94;
    final haloSize = height * 0.70;
    final cardBorder = data.isDark
        ? Colors.white.withValues(alpha: 0.07)
        : ShukColors.line;

    return Center(
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Rounded backdrop card
          Container(
            width: cardSize,
            height: cardSize * 0.94,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(52),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: data.isDark
                    ? const [Color(0xFF24262D), Color(0xFF16171A)]
                    : const [Colors.white, Color(0xFFFFF4EC)],
              ),
              border: Border.all(color: cardBorder),
              boxShadow: [
                BoxShadow(
                  color: data.isDark
                      ? Colors.black.withValues(alpha: 0.4)
                      : ShukColors.ink.withValues(alpha: 0.08),
                  blurRadius: 32,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
          ),

          // Inner halo
          Container(
            width: haloSize,
            height: haloSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: data.isDark ? null : const Color(0xFFFDECE2),
              gradient: data.isDark
                  ? RadialGradient(
                      colors: [
                        const Color(0xFF2C2F37),
                        const Color(0xFF1A1B1F).withValues(alpha: 0.0),
                      ],
                      stops: const [0.30, 1.0],
                    )
                  : null,
            ),
          ),

          // Decorative accent ring
          Positioned(
            left: 4,
            bottom: 8,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ShukColors.orange.withValues(alpha: 0.28),
                  width: 1.4,
                ),
              ),
            ),
          ),

          // Animated 3D owl exported from the bundled HTML scene.
          SizedBox(
            width: cardSize * 0.94,
            height: height * 0.90,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(44),
              child: OwlAnimationView(
                scene: index,
                fallbackAsset: data.imageAsset,
              ),
            ),
          ),

          // Floating accent badges
          if (data.badges.isNotEmpty)
            Positioned(
              top: 4,
              left: -2,
              child: Transform.translate(
                offset: Offset(0, -floatValue * 0.7),
                child: _buildBadge(data.badges[0], data.isDark),
              ),
            ),
          if (data.badges.length > 1)
            Positioned(
              bottom: 12,
              right: -4,
              child: Transform.translate(
                offset: Offset(0, floatValue * 0.7),
                child: _buildBadge(data.badges[1], data.isDark),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBadge(IconData icon, bool isDark) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2C33) : Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : ShukColors.line,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Icon(icon, size: 20, color: ShukColors.orange),
    );
  }

  /// Indicator dots with an expanding active pill
  Widget _buildIndicatorDots(bool isDark) {
    final inactiveColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0xFFDFE2E8);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        _pages.length,
        (index) {
          final isActive = _currentPage == index;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeInOutCubic,
              );
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: isActive ? 26 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: isActive ? ShukColors.orange : inactiveColor,
                borderRadius: BorderRadius.circular(4),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: ShukColors.orange.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
            ),
          );
        },
      ),
    );
  }

  /// Primary pill CTA button
  Widget _buildCtaButton(bool isLastPage) {
    return GestureDetector(
      onTapDown: (_) => _buttonBounceController.reverse(),
      onTapUp: (_) {
        _buttonBounceController.forward();
        _onNext();
      },
      onTapCancel: () => _buttonBounceController.forward(),
      child: ScaleTransition(
        scale: _buttonBounceAnimation,
        child: Container(
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(29),
            gradient: const LinearGradient(
              colors: [ShukColors.orange, ShukColors.brandDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: ShukColors.orange.withValues(alpha: 0.38),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              const SizedBox(width: 44),
              Expanded(
                child: Center(
                  child: Text(
                    isLastPage ? 'Get Started' : 'Continue',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.18),
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}
