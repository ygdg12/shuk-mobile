import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/session.dart';
import '../../features/auth/widgets/sign_in_sheet.dart';
import '../../features/posts/votes_repository.dart';
import '../api_error.dart';
import '../formatting.dart';
import '../theme.dart';
import 'shuk_avatar.dart';

/// Modern social feed post card matching the reference design.
///
/// Top: Avatar + Username + Time + ⋯ menu
/// Middle: Post content / title & body preview
/// Media: Image/video preview if attached
/// Bottom: ❤️ Likes | 💬 Comments | ↗ Share | 🔖 Bookmark
class ShukPostCard extends ConsumerStatefulWidget {
  const ShukPostCard({
    super.key,
    required this.post,
    required this.onTap,
    required this.onComment,
    this.showCommunity = true,
  });

  final Map<String, dynamic> post;
  final VoidCallback onTap;
  final VoidCallback onComment;
  final bool showCommunity;

  @override
  ConsumerState<ShukPostCard> createState() => _ShukPostCardState();
}

class _ShukPostCardState extends ConsumerState<ShukPostCard> {
  bool _voting = false;
  int? _optimisticVote;
  int? _optimisticScore;

  Future<void> _toggleLike() async {
    final postId = widget.post['id'] as String?;
    if (postId == null || postId.isEmpty || _voting) return;
    if (!requireRegistered(
      context,
      ref.read(sessionProvider),
      action: 'like posts',
    )) {
      return;
    }

    final previous = asInt(widget.post['myVote']);
    final previousScore = asInt(widget.post['voteScore']);
    final next = previous == 1 ? 0 : 1;
    final delta = previous == 1 ? -1 : 1 - previous;
    setState(() {
      _voting = true;
      _optimisticVote = next;
      _optimisticScore = previousScore + delta;
      widget.post['myVote'] = next;
      widget.post['voteScore'] = previousScore + delta;
    });

    try {
      final result = await ref
          .read(votesRepositoryProvider)
          .cast(postId: postId, value: 1);
      if (!mounted) return;
      if (result['value'] is int) {
        final serverVote = result['value'] as int;
        setState(() {
          _optimisticVote = serverVote;
          widget.post['myVote'] = serverVote;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _optimisticVote = null;
        _optimisticScore = null;
        widget.post['myVote'] = previous;
        widget.post['voteScore'] = previousScore;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(describeError(e, fallback: 'Could not update like')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _voting = false;
          _optimisticVote = null;
          _optimisticScore = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final title = (post['title'] as String? ?? '').trim();
    final body = (post['bodyPreview'] as String? ??
            post['body'] as String? ??
            '')
        .trim();
    final comments = asInt(post['commentCount']);
    final rawLikes = post['voteScore'] ??
        post['likeCount'] ??
        post['upvoteCount'] ??
        post['score'];
    final likes = _optimisticScore ?? (rawLikes != null ? asInt(rawLikes) : 0);
    final liked = (_optimisticVote ?? asInt(post['myVote'])) == 1;
    final type = post['type'] as String? ?? 'text';
    final time = relativeTime(post['createdAt'] as String?);
    final author = asMap(post['author']);
    final username = author?['username'] as String?;
    final avatarUrl = author?['avatarUrl'] as String?;
    final link = (post['linkUrl'] as String? ?? '').trim();
    final media = asMapList(post['media']);
    final mediaUrl = media.isEmpty ? null : media.first['url'] as String?;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final displayName = (username != null && username.isNotEmpty)
        ? username
        : 'Anonymous';

    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Avatar + Username & Time + ⋯ menu
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: username == null
                        ? null
                        : () => context.push('/u/$username'),
                    child: ShukAvatar(
                      username: username ?? 'anon',
                      imageUrl: avatarUrl,
                      size: 40,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: username == null
                              ? null
                              : () => context.push('/u/$username'),
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 1.5),
                        Text(
                          time.isEmpty ? 'Just now' : time,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:       TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: ShukColors.inkFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                        Icon(
                    Icons.more_horiz_rounded,
                    size: 20,
                    color: ShukColors.inkFaint,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Content Area
              if (title.isNotEmpty && body.isNotEmpty && title != body) ...[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.45,
                    color: ShukColors.inkMuted,
                  ),
                ),
              ] else if (title.isNotEmpty) ...[
                Text(
                  title,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                    color: scheme.onSurface,
                  ),
                ),
              ] else if (body.isNotEmpty) ...[
                Text(
                  body,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                    color: scheme.onSurface,
                  ),
                ),
              ],

              // Media Section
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

              // Link Chip
              if (link.isNotEmpty && type == 'link') ...[
                const SizedBox(height: 10),
                _LinkChip(url: link),
              ],

              const SizedBox(height: 14),

              // Bottom Action Row: ❤️ | 💬 | ↗ | flex | 🔖
              Row(
                children: [
                  // Likes
                  InkWell(
                    onTap: _voting ? () {} : _toggleLike,
                    borderRadius: ShukRadius.pill,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            liked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 19,
                            color: liked ? ShukColors.brand : ShukColors.inkMuted,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            compactCount(likes),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: liked
                                  ? ShukColors.brand
                                  : ShukColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Comments
                  InkWell(
                    onTap: widget.onComment,
                    borderRadius: ShukRadius.pill,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.mode_comment_outlined,
                            size: 17,
                            color: ShukColors.inkMuted,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            compactCount(comments),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: ShukColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Share
                        Icon(
                    Icons.reply_rounded,
                    size: 20,
                    color: ShukColors.inkMuted,
                  ),

                  const Spacer(),

                  // Bookmark
                        Icon(
                    Icons.bookmark_border_rounded,
                    size: 19,
                    color: ShukColors.inkMuted,
                  ),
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

class _LinkChip extends StatelessWidget {
  const _LinkChip({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final host = Uri.tryParse(url)?.host.replaceFirst('www.', '') ?? url;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: ShukColors.field,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.link_rounded,
            size: 14,
            color: scheme.primary,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              host.isEmpty ? url : host,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:       TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: ShukColors.inkMuted,
              ),
            ),
          ),
                Icon(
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
