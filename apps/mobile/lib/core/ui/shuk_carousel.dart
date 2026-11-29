import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';

/// One page of a [ShukCarousel].
class ShukCarouselSlide {
  const ShukCarouselSlide({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    this.eyebrow = 'FEATURED',
    this.imageUrl,
    this.duration,
    this.onTap,
    this.ctaText,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String eyebrow;
  final String? ctaText;

  /// Two-stop gradient, top-left to bottom-right. Serves as the card's
  /// backdrop, and as the fallback when [imageUrl] fails to load.
  final List<Color> colors;

  /// Optional background image. When present it covers the card and a dark
  /// scrim keeps the caption legible.
  final String? imageUrl;

  /// How long this slide stays on screen before the next one. Defaults to the
  /// carousel's [ShukCarousel.interval].
  final Duration? duration;

  final VoidCallback? onTap;
}

/// A hero strip that cycles through its slides on its own.
///
/// Used just under the home app bar: it advances after each slide's own
/// duration (or [interval]) and loops back to the start, and a manual swipe
/// restarts the countdown from the newly visible slide.
class ShukCarousel extends StatefulWidget {
  const ShukCarousel({
    super.key,
    required this.slides,
    this.interval = const Duration(seconds: 4),
    this.height = 186,
  });

  final List<ShukCarouselSlide> slides;
  final Duration interval;
  final double height;

  @override
  State<ShukCarousel> createState() => _ShukCarouselState();
}

class _ShukCarouselState extends State<ShukCarousel> {
  late final PageController _controller = PageController(viewportFraction: 0.92);
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  Duration get _currentDuration =>
      widget.slides.isEmpty
          ? widget.interval
          : (widget.slides[_index].duration ?? widget.interval);

  void _schedule() {
    _timer?.cancel();
    // A single slide has nothing to advance to.
    if (widget.slides.length < 2) return;
    _timer = Timer(_currentDuration, _advance);
  }

  void _advance() {
    if (!mounted || !_controller.hasClients || widget.slides.length < 2) {
      return;
    }
    final next = (_index + 1) % widget.slides.length;
    _controller.animateToPage(
      next,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.slides.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.slides.length,
            onPageChanged: (i) {
              setState(() => _index = i);
              _schedule();
            },
            itemBuilder: (context, i) {
              final slide = widget.slides[i];
              final colorKey = slide.colors.map((c) => c.toARGB32()).join('_');
              return _SlideCard(
                key: ValueKey('${slide.title}_$colorKey'),
                slide: slide,
              );
            },
          ),
        ),
        const SizedBox(height: 11),
        _Dots(count: widget.slides.length, index: _index),
        const SizedBox(height: 5),
      ],
    );
  }
}

class _SlideCard extends StatelessWidget {
  const _SlideCard({super.key, required this.slide});

  final ShukCarouselSlide slide;

  @override
  Widget build(BuildContext context) {
    final hasImage = slide.imageUrl != null && slide.imageUrl!.isNotEmpty;
    final colors = slide.colors.length >= 2
        ? slide.colors
        : [slide.colors.first, slide.colors.first];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: colors.first.withValues(alpha: 0.24),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: slide.onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.first,
                  ),
                ),
                if (hasImage) ...[
                  Image.network(
                    slide.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0x66000000),
                    ),
                  ),
                ] else ...[
                  Positioned(
                    right: -28,
                    bottom: -34,
                    child: Icon(
                      slide.icon,
                      size: 164,
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                  Positioned(
                    right: 34,
                    top: -44,
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: ShukRadius.pill,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.22),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  slide.icon,
                                  color: Colors.white,
                                  size: 12,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  slide.eyebrow,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          if (slide.onTap != null)
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.24),
                                ),
                              ),
                              child: const Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 15,
                              ),
                            ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        slide.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          height: 1.15,
                          shadows: [
                            Shadow(color: Colors.black26, blurRadius: 8),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        slide.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontSize: 12,
                          height: 1.25,
                          fontWeight: FontWeight.w500,
                          shadows: const [
                            Shadow(color: Colors.black26, blurRadius: 8),
                          ],
                        ),
                      ),
                      if (slide.ctaText != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: ShukColors.gold,
                            borderRadius: ShukRadius.pill,
                            boxShadow: [
                              BoxShadow(
                                color: ShukColors.gold.withValues(alpha: 0.35),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                slide.ctaText!,
                                style:       TextStyle(
                                  color: ShukColors.dark,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 4),
                                    Icon(
                                Icons.arrow_forward_rounded,
                                size: 14,
                                color: ShukColors.dark,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final active = i == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: active ? 22 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: active ? ShukColors.brand : ShukColors.line,
            borderRadius: ShukRadius.pill,
          ),
        );
      }),
    );
  }
}
