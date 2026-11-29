import 'package:flutter/material.dart';

import '../theme.dart';

/// Segmented pill tabs matching the modern Shuk design.
///
/// Full-width row of equal pills; the active one fills with solid brand color
/// (Muted Lavender) and white text, while inactive pills use a soft dusty-rose tint.
class ShukPillTabs extends StatelessWidget {
  const ShukPillTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.icons,
    this.badges,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final List<IconData>? icons;
  final List<int>? badges;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  borderRadius: ShukRadius.pill,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected
                          ? ShukColors.brand
                          : (isDark
                              ? ShukColors.fieldDark
                              : ShukColors.dustyRose.withValues(alpha: 0.35)),
                      borderRadius: ShukRadius.pill,
                      boxShadow: i == selected
                          ? [
                              BoxShadow(
                                color: ShukColors.brand.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icons != null && i < icons!.length) ...[
                          Icon(
                            icons![i],
                            size: 15,
                            color: i == selected
                                ? Colors.white
                                : (isDark
                                    ? const Color(0xFFB9B4BF)
                                    : ShukColors.inkMuted),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            labels[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.1,
                              color: i == selected
                                  ? Colors.white
                                  : (isDark
                                      ? const Color(0xFFB9B4BF)
                                      : ShukColors.ink),
                            ),
                          ),
                        ),
                        if (badges != null &&
                            i < badges!.length &&
                            badges![i] > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: i == selected
                                  ? Colors.white.withValues(alpha: 0.28)
                                  : Theme.of(context).colorScheme.primary,
                              borderRadius: ShukRadius.pill,
                            ),
                            child: Text(
                              badges![i] > 99 ? '99+' : '${badges![i]}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
