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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final activeBg = scheme.primary;
    final inactiveBg = scheme.primary.withValues(alpha: isDark ? 0.16 : 0.10);
    final inactiveFg = scheme.onSurface.withValues(alpha: isDark ? 0.78 : 0.72);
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
                      color: i == selected ? activeBg : inactiveBg,
                      borderRadius: ShukRadius.pill,
                      boxShadow: i == selected
                          ? [
                              BoxShadow(
                                color: activeBg.withValues(alpha: 0.30),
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
                            color: i == selected ? Colors.white : inactiveFg,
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
                                  : scheme.onSurface,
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
                                  : activeBg,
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
