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
      subtitle: 'Share your thoughts, stories,\nand ideas — anytime, anywhere.\nWe\'re here for you.',
      imageAsset: 'assets/images/onboarding_ideas.png',
      isDark: false,
      badges: [Icons.auto_awesome_rounded, Icons.favorite_rounded],
    ),
    // Slide 2: Connect & Be Heard
    OnboardingData(
      tag: 'COMMUNITY',
      titlePrefix: 'Connect &\n',
      titleHighlight: 'Be Heard',
      subtitle: 'Join a community of real people.\nShare, support, and grow\ntogether.',
      imageAsset: 'assets/images/onboarding_connect.png',
      isDark: true,
      badges: [Icons.forum_rounded, Icons.people_alt_rounded],
    ),
    // Slide 3: Grow Together
    OnboardingData(
      tag: 'GROWTH',
      titlePrefix: 'Grow ',
      titleHighlight: 'Together',
      subtitle: 'Discover new perspectives,\nfind your people, and be part\nof something bigger.',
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
    final lightColor = ShukColors.canvas;
    final darkColor = ShukColors.dark;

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

  /// Soft ambient glows - disabled so there is nothing behind the owl
  Widget _buildBackdrop(bool isDark) {
    return const SizedBox.shrink();
  }

  /// Top app bar with step counter and Skip action (no logo)
  Widget _buildTopBar(bool isDark, bool isLastPage) {
    final muted = isDark ? const Color(0xFFA1A7B3) : ShukColors.inkMuted;
    final chipBg = isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white;
    final chipBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : ShukColors.line;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
      child: Row(
        children: [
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
          const Spacer(),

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

              // Illustration with micro-floating animation (clean, no background)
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
                      style: TextStyle(color: ShukColors.brand),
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
        color: ShukColors.brand.withValues(alpha: data.isDark ? 0.16 : 0.10),
        borderRadius: ShukRadius.pill,
        border: Border.all(color: ShukColors.brand.withValues(alpha: 0.20)),
      ),
      child: Text(
        data.tag,
        style: TextStyle(
          color: ShukColors.brand,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  /// Clean illustration: ONLY the owl, with no background cards, halos, rings, or badges
  Widget _buildIllustration(OnboardingData data, double height, int index) {
    return Center(
      child: SizedBox(
        width: height * 0.95,
        height: height * 0.95,
        child: OwlAnimationView(scene: index, fallbackAsset: data.imageAsset),
      ),
    );
  }

  /// Indicator dots with an expanding active pill
  Widget _buildIndicatorDots(bool isDark) {
    final inactiveColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0xFFDFE2E8);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_pages.length, (index) {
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
              color: isActive ? ShukColors.brand : inactiveColor,
              borderRadius: BorderRadius.circular(4),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: ShukColors.brand.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
          ),
        );
      }),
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
            color: ShukColors.brand,
            boxShadow: [
              BoxShadow(
                color: ShukColors.brand.withValues(alpha: 0.38),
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
