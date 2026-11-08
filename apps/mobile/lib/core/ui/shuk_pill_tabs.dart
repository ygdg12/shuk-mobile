import 'package:flutter/material.dart';

import '../theme.dart';

/// Segmented pill tabs used on Home (feed kinds) and Chats (Messages/Rooms).
///
/// Full-width row of equal pills; the active one fills with the brand gradient
/// so the selection reads at a glance against white surfaces. Optional icons
/// let a screen add a little more personality without changing the rhythm.
class ShukPillTabs extends StatelessWidget {
  const ShukPillTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.icons,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final List<IconData>? icons;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: ShukColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: InkWell(
                  borderRadius: ShukRadius.pill,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: i == selected
                          ? const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [ShukColors.brand, ShukColors.brandDark],
                            )
                          : null,
                      color: i == selected ? null : ShukColors.field,
                      borderRadius: ShukRadius.pill,
                      border: Border.all(
                        color: i == selected
                            ? Colors.transparent
                            : ShukColors.line,
                      ),
                      boxShadow: i == selected
                          ? [
                              BoxShadow(
                                color: ShukColors.brand.withValues(alpha: 0.22),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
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
                                : ShukColors.inkMuted,
                          ),
                          const SizedBox(width: 6),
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
                                  : ShukColors.inkMuted,
                            ),
                          ),
                        ),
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
