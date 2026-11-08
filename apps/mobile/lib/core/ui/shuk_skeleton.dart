import 'package:flutter/material.dart';

import '../theme.dart';

/// A softly pulsing placeholder block used while content is loading.
///
/// The shimmer is a single shared animation driven per widget, which keeps the
/// effect cheap and lets skeleton screens read as one cohesive surface.
class ShukSkeleton extends StatefulWidget {
  const ShukSkeleton({
    super.key,
    required this.width,
    required this.height,
    this.radius = 10,
    this.shape = BoxShape.rectangle,
  });

  final double width;
  final double height;
  final double radius;
  final BoxShape shape;

  @override
  State<ShukSkeleton> createState() => _ShukSkeletonState();
}

class _ShukSkeletonState extends State<ShukSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            shape: widget.shape,
            borderRadius: widget.shape == BoxShape.circle
                ? null
                : BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                ShukColors.lineSoft,
                Color.lerp(ShukColors.lineSoft, ShukColors.line, t)!,
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Full-width placeholder that mirrors the real post card's rhythm.
class ShukPostSkeleton extends StatelessWidget {
  const ShukPostSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ShukColors.surface,
        borderRadius: ShukRadius.card,
        border: Border.all(color: ShukColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ShukSkeleton(width: 46, height: 46, radius: 14),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ShukSkeleton(width: double.infinity, height: 13),
                    const SizedBox(height: 8),
                    FractionallySizedBox(
                      widthFactor: 0.72,
                      child: const ShukSkeleton(
                        width: double.infinity,
                        height: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const ShukSkeleton(width: double.infinity, height: 9, radius: 5),
          const SizedBox(height: 7),
          const FractionallySizedBox(
            widthFactor: 0.55,
            child: ShukSkeleton(width: double.infinity, height: 9, radius: 5),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const ShukSkeleton(
                width: 24,
                height: 24,
                shape: BoxShape.circle,
              ),
              const SizedBox(width: 8),
              const ShukSkeleton(width: 96, height: 9, radius: 5),
              const Spacer(),
              const ShukSkeleton(width: 54, height: 24, radius: 999),
            ],
          ),
        ],
      ),
    );
  }
}

/// A page's worth of card skeletons, suitable for any list-based screen.
class ShukSkeletonList extends StatelessWidget {
  const ShukSkeletonList({super.key, this.count = 4, this.top = 8});

  final int count;
  final double top;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: top, bottom: 24),
      children: List.generate(count, (_) => const ShukPostSkeleton()),
    );
  }
}

/// Skeleton for the wide, tinted header panels used on section screens.
class ShukPanelSkeleton extends StatelessWidget {
  const ShukPanelSkeleton({super.key, this.height = 92});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      padding: const EdgeInsets.all(16),
      height: height,
      decoration: BoxDecoration(
        color: ShukColors.surface,
        borderRadius: ShukRadius.card,
        border: Border.all(color: ShukColors.line),
      ),
      child: Row(
        children: [
          const ShukSkeleton(width: 48, height: 48, radius: 14),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const ShukSkeleton(width: 150, height: 12),
                const SizedBox(height: 10),
                const ShukSkeleton(width: double.infinity, height: 9, radius: 5),
                const SizedBox(height: 7),
                FractionallySizedBox(
                  widthFactor: 0.65,
                  child: const ShukSkeleton(
                    width: double.infinity,
                    height: 9,
                    radius: 5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
