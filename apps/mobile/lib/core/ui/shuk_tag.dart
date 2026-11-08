import 'package:flutter/material.dart';

/// A "special" interest tag: a member's chosen topics rendered as coloured
/// pills. The colour is derived from the slug so the same interest always reads
/// the same way without the backend having to assign one.
class ShukTag extends StatelessWidget {
  const ShukTag({super.key, required this.slug, required this.label});

  final String slug;
  final String label;

  @override
  Widget build(BuildContext context) {
    final hue = slug.isEmpty
        ? 220.0
        : (slug.codeUnits.reduce((a, b) => a + b) % 360).toDouble();
    final background = HSLColor.fromAHSL(1, hue, 0.55, 0.93).toColor();
    final foreground = HSLColor.fromAHSL(1, hue, 0.6, 0.32).toColor();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_rounded, size: 12, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders a profile's derived interest tags. Reads `{ slug, label }` maps as
/// returned by the users endpoints and renders nothing when the list is empty.
class ShukTagWrap extends StatelessWidget {
  const ShukTagWrap({super.key, required this.tags, this.spacing = 8});

  final List<dynamic> tags;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final items = tags.whereType<Map>().toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final tag in items)
          ShukTag(
            slug: tag['slug'] as String? ?? '',
            label: tag['label'] as String? ?? '',
          ),
      ],
    );
  }
}
