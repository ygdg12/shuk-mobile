import 'package:flutter/material.dart';

/// Circular avatar. Renders the member's uploaded picture when one is set,
/// otherwise falls back to deterministic initials.
class ShukAvatar extends StatelessWidget {
  const ShukAvatar({
    super.key,
    required this.username,
    this.imageUrl,
    this.size = 40,
  });

  final String? username;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final name = (username ?? '').trim();
    final url = (imageUrl ?? '').trim();

    // Deterministic hue per user so avatars stay recognisable between screens.
    final hue = name.isEmpty
        ? 220.0
        : (name.codeUnits.reduce((a, b) => a + b) % 360).toDouble();
    final background = HSLColor.fromAHSL(1, hue, 0.55, 0.94).toColor();
    final foreground = HSLColor.fromAHSL(1, hue, 0.62, 0.32).toColor();

    Widget initials() => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: TextStyle(
          color: foreground,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );

    if (url.isEmpty) return initials();

    return ClipOval(
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        // A broken or slow image must never leave a blank hole where a face
        // should be, so the initials stand in for both failure and loading.
        errorBuilder: (_, _, _) => initials(),
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : initials(),
      ),
    );
  }
}
