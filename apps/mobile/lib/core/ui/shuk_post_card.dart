import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../formatting.dart';
import '../theme.dart';
import 'shuk_avatar.dart';

const _postTypeMeta = <String, ({IconData icon, String label, Color color})>{
  'text': (
    icon: Icons.notes_rounded,
    label: 'Text',
    color: ShukColors.brand,
  ),
  'link': (
    icon: Icons.link_rounded,
    label: 'Link',
    color: Color(0xFF0EA5E9),
  ),
  'image': (
    icon: Icons.image_rounded,
    label: 'Photo',
    color: Color(0xFF8B5CF6),
  ),
  'video': (
    icon: Icons.play_circle_outline_rounded,
    label: 'Video',
    color: Color(0xFFE11D48),
  ),
  'poll': (
    icon: Icons.poll_rounded,
    label: 'Poll',
    color: ShukColors.positive,
  ),
};

/// Feed/community post card: a white hairline-bordered surface, meant to be
/// padded inside a canvas-grey list.
///
/// The plain list endpoints return only `id, communityId, authorId, type,
/// status, title, commentCount, createdAt`, while the feed expands `author`,
/// `community`, `bodyPreview`, `linkUrl` and cover `media` — so the richer
/// rows render whenever the payload carries them and the card still reads
/// cleanly when it does not.
class ShukPostCard extends StatelessWidget {
  const ShukPostCard({
    super.key,
    required this.post,
    required this.onTap,
    this.showCommunity = true,
  });

  final Map<String, dynamic> post;
  final VoidCallback onTap;

  /// Community detail already names the community in its own hero, so it can
  /// turn the per-card kicker off without losing the type badge.
  final bool showCommunity;

  @override
  Widget build(BuildContext context) {
    final title = (post['title'] as String? ?? '').trim();
    final comments = asInt(post['commentCount']);
    final type = post['type'] as String? ?? 'text';
    final meta = _postTypeMeta[type] ?? _postTypeMeta['text']!;
    final time = relativeTime(post['createdAt'] as String?);
    final author = asMap(post['author']);
    final username = author?['username'] as String?;
    final avatarUrl = author?['avatarUrl'] as String?;
    final community = asMap(post['community']);
    final communityName = community?['name'] as String?;
    final communitySlug = community?['slug'] as String?;
    final body = (post['bodyPreview'] as String? ?? '').trim();
    final link = (post['linkUrl'] as String? ?? '').trim();
    final media = asMapList(post['media']);
    final mediaUrl = media.isEmpty ? null : media.first['url'] as String?;

    final kicker = showCommunity && communityName != null
        ? 'c/$communitySlug'
        : meta.label;

    return Material(
      color: ShukColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: const BorderSide(color: ShukColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TypeTile(icon: meta.icon, color: meta.color),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: _Kicker(
                                label: kicker,
                                icon: showCommunity && communityName != null
                                    ? Icons.groups_rounded
                                    : meta.icon,
                                color: showCommunity && communityName != null
                                    ? ShukColors.brand
                                    : meta.color,
                                onTap:
                                    communitySlug == null || !showCommunity
                                    ? null
                                    : () =>
                                          context.push('/communities/$communitySlug'),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Container(
                              width: 3,
                              height: 3,
                              decoration: const BoxDecoration(
                                color: ShukColors.inkFaint,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                time.isEmpty ? meta.label : time,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: ShukColors.inkFaint,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(
                          title.isEmpty ? '(untitled)' : title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 1.34,
                            color: ShukColors.ink,
                            letterSpacing: -0.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (body.isNotEmpty) ...[
                const SizedBox(height: 9),
                Padding(
                  padding: const EdgeInsets.only(left: 59),
                  child: Text(
                    body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: ShukColors.inkMuted,
                    ),
                  ),
                ),
              ],
              if (mediaUrl != null && mediaUrl.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.passthrough,
                    children: [
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.network(
                          mediaUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                      if (type == 'video')
                        const Positioned.fill(
                          child: ColoredBox(
                            color: Color(0x33000000),
                            child: Center(
                              child: _PlayBadge(),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (link.isNotEmpty && type == 'link') ...[
                const SizedBox(height: 12),
                _LinkChip(url: link),
              ],
              const SizedBox(height: 13),
              Row(
                children: [
                  ShukAvatar(
                    username: username,
                    imageUrl: avatarUrl,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      borderRadius: ShukRadius.pill,
                      onTap: username == null
                          ? null
                          : () => context.push('/u/$username'),
                      child: Text(
                        username == null ? 'Unknown author' : 'u/$username',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: ShukColors.ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CommentPill(count: comments),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vertical gap + side padding around one post card in a list.
const postCardInset = EdgeInsets.fromLTRB(16, 5, 16, 5);

class _TypeTile extends StatelessWidget {
  const _TypeTile({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Icon(icon, size: 21, color: color),
    );
  }
}

class _Kicker extends StatelessWidget {
  const _Kicker({
    required this.label,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: ShukRadius.pill,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentPill extends StatelessWidget {
  const _CommentPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: ShukColors.field,
        borderRadius: ShukRadius.pill,
        border: Border.all(color: ShukColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.mode_comment_outlined,
            size: 13,
            color: ShukColors.inkMuted,
          ),
          const SizedBox(width: 4),
          Text(
            compactCount(count),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: ShukColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkChip extends StatelessWidget {
  const _LinkChip({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(url)?.host.replaceFirst('www.', '') ?? url;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: ShukColors.field,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: ShukColors.line),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.link_rounded,
            size: 14,
            color: Color(0xFF0EA5E9),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              host.isEmpty ? url : host,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: ShukColors.inkMuted,
              ),
            ),
          ),
          const Icon(
            Icons.north_east_rounded,
            size: 13,
            color: ShukColors.inkFaint,
          ),
        ],
      ),
    );
  }
}

class _PlayBadge extends StatelessWidget {
  const _PlayBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
      ),
      child: const Icon(
        Icons.play_arrow_rounded,
        color: Colors.white,
        size: 28,
      ),
    );
  }
}
