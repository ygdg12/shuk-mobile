import 'package:flutter/material.dart';

import '../theme.dart';

/// A cover-photo profile header.
///
/// The banner paints as a full-width strip behind the round avatar, which
/// straddles the banner's lower edge; the name and joined-date sit below on the
/// normal page background. When no banner is set the brand gradient stands in.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    this.bannerUrl,
    required this.avatar,
    required this.child,
    this.coverHeight = 136,
    this.overlap = 48,
  });

  final String? bannerUrl;

  /// The round avatar, already wrapped in its white ring. It is centred and
  /// pulled down by [overlap] so half of it sits over the banner.
  final Widget avatar;

  /// Content shown beneath the avatar (typically the name and joined date).
  final Widget child;

  final double coverHeight;
  final double overlap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: coverHeight + overlap,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: coverHeight,
                child: _cover(),
              ),
              Positioned(top: coverHeight - overlap, child: avatar),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: child,
        ),
      ],
    );
  }

  Widget _cover() {
    final url = bannerUrl?.trim();
    return Stack(
      fit: StackFit.expand,
      children: [
        if (url == null || url.isEmpty)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [ShukColors.brand, ShukColors.brandDark],
              ),
            ),
          )
        else
          Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [ShukColors.brand, ShukColors.brandDark],
                ),
              ),
            ),
          ),
        Positioned(
          right: -36,
          top: -54,
          child: Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.18),
                width: 1.5,
              ),
            ),
          ),
        ),
        Positioned(
          left: -58,
          bottom: -82,
          child: Container(
            width: 190,
            height: 190,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 54,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0x33000000)],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
