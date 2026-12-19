import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api_error.dart';
import '../../../core/auto_refresh.dart';
import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/states.dart';
import '../../../core/ui/user_avatar.dart';
import '../../auth/session.dart';
import '../../auth/widgets/sign_in_sheet.dart';
import '../../comments/comments_repository.dart';
import '../../notifications/notifications_controller.dart';
import '../posts_repository.dart';

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.postId,
    this.focusComments = false,
  });

  final String postId;
  final bool focusComments;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen>
    with SilentRefreshMixin {
  Map<String, dynamic>? _post;
  List<Map<String, dynamic>> _rawComments = [];
  List<_CommentNode> _comments = [];
  final _commentCtrl = TextEditingController();
  final _commentFocus = FocusNode();
  bool _loading = true;
  String? _error;
  bool _posting = false;
  bool _didFocusComments = false;

  @override
  Future<void> silentRefresh() async {
    if (_loading || _posting) return;
    try {
      final results = await Future.wait([
        ref.read(postsRepositoryProvider).getPost(widget.postId),
        ref.read(commentsRepositoryProvider).list(widget.postId),
      ]);
      if (!mounted) return;
      final nextPost = results[0];
      final nextRawComments = asMapList(results[1]['data']);
      final postChanged = !jsonDataEquals(_post, nextPost);
      final commentsChanged = !jsonDataEquals(_rawComments, nextRawComments);
      if (!postChanged && !commentsChanged && _error == null) return;
      setState(() {
        if (postChanged) _post = nextPost;
        if (commentsChanged) {
          _rawComments = nextRawComments;
          _comments = _buildCommentTree(nextRawComments);
        }
        _error = null;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        ref.read(postsRepositoryProvider).getPost(widget.postId),
        ref.read(commentsRepositoryProvider).list(widget.postId),
      ]);
      if (!mounted) return;
      final rawComments = asMapList(results[1]['data']);
      setState(() {
        _post = results[0];
        _rawComments = rawComments;
        _comments = _buildCommentTree(rawComments);
        _error = null;
      });
      if (widget.focusComments && !_didFocusComments && mounted) {
        _didFocusComments = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _commentFocus.requestFocus();
        });
      }
      if (ref.read(sessionProvider).isRegistered) {
        unawaited(
          ref
              .read(notificationsProvider.notifier)
              .markContextRead(postId: widget.postId),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = describeError(e, fallback: 'Could not load this post'),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitComment() async {
    final body = _commentCtrl.text.trim();
    if (body.isEmpty || _posting) return;
    if (!requireRegistered(context, ref.read(sessionProvider),
        action: 'post a comment')) {
      return;
    }
    setState(() => _posting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(commentsRepositoryProvider).create(widget.postId, body);
      _commentCtrl.clear();
      await _load();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(describeError(e, fallback: 'Could not post comment')),
        ),
      );
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _post == null) {
      return Scaffold(
        appBar: AppBar(leading: const ShukBackButton()),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_post == null) {
      return Scaffold(
        appBar: AppBar(leading: const ShukBackButton()),
        body: ErrorView(
          message: _error ?? 'This post is unavailable',
          onRetry: _load,
        ),
      );
    }

    final post = _post!;
    final author = asMap(post['author']);
    final community = asMap(post['community']);
    final session = ref.watch(sessionProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: Text(community?['name'] as String? ?? 'Post'),
        actions: [
          if (community?['slug'] != null)
            IconButton(
              tooltip: 'Open community',
              icon: const Icon(Icons.groups_outlined),
              onPressed: () =>
                  context.push('/communities/${community!['slug']}'),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    decoration: BoxDecoration(
                      color: ShukColors.surface,
                      borderRadius: ShukRadius.card,
                      border: Border.all(color: ShukColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PostHeader(
                          author: author?['username'] as String?,
                          authorAvatarUrl: author?['avatarUrl'] as String?,
                          createdAt: post['createdAt'] as String?,
                          commentCount: asInt(post['commentCount']),
                          status: post['status'] as String?,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          post['title'] as String? ?? '',
                          style:       TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.45,
                            height: 1.28,
                            color: ShukColors.ink,
                          ),
                        ),
                        if (post['type'] == 'link' &&
                            post['linkUrl'] != null) ...[
                          const SizedBox(height: 12),
                          _InlineLinkHint(),
                        ] else if ((post['body'] as String? ?? '')
                            .trim()
                            .isNotEmpty) ...[
                          const SizedBox(height: 12),
                          SelectableText(
                            post['body'] as String,
                            style:       TextStyle(
                              fontSize: 15.5,
                              height: 1.62,
                              color: ShukColors.ink,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (post['type'] == 'link' && post['linkUrl'] != null)
                    _LinkPreview(url: post['linkUrl'] as String),
                  if (post['media'] != null)
                    _MediaStrip(media: asMapList(post['media'])),
                  if (post['poll'] != null)
                    _PollCard(poll: asMap(post['poll'])),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 26, 16, 6),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ShukColors.brandSoft,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child:       Icon(
                            Icons.mode_comment_outlined,
                            size: 16,
                            color: ShukColors.brand,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Text(
                          'Comments',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(width: 8),
                        if (_comments.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: ShukColors.field,
                              borderRadius: ShukRadius.pill,
                              border: Border.all(color: ShukColors.line),
                            ),
                            child: Text(
                              '${_countAll(_comments)}',
                              style:       TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: ShukColors.inkMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_comments.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 34),
                      child: EmptyState(
                        icon: Icons.mode_comment_outlined,
                        title: 'No comments yet',
                        message: 'Start the conversation.',
                      ),
                    )
                  else
                    ..._comments.expand((node) => node.build(context)),
                ],
              ),
            ),
          ),
          _CommentComposer(
            controller: _commentCtrl,
            focusNode: _commentFocus,
            posting: _posting,
            username: session.username,
            avatarUrl: session.avatarUrl,
            onSubmit: _submitComment,
          ),
        ],
      ),
    );
  }

  static int _countAll(List<_CommentNode> nodes) =>
      nodes.fold(0, (sum, n) => sum + 1 + _countAll(n.children));
}

class _PostHeader extends StatelessWidget {
  const _PostHeader({
    required this.author,
    required this.authorAvatarUrl,
    required this.createdAt,
    required this.commentCount,
    required this.status,
  });

  final String? author;
  final String? authorAvatarUrl;
  final String? createdAt;
  final int commentCount;
  final String? status;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: ShukRadius.pill,
          onTap: author == null ? null : () => context.push('/u/$author'),
          child: UserAvatar(
            username: author,
            imageUrl: authorAvatarUrl,
            size: 36,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: InkWell(
                      borderRadius: ShukRadius.field,
                      onTap: author == null
                          ? null
                          : () => context.push('/u/$author'),
                      child: Text(
                        author == null ? 'unknown' : 'u/$author',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:       TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: ShukColors.ink,
                        ),
                      ),
                    ),
                  ),
                  if (status == 'pending_approval') ...[
                    const SizedBox(width: 8),
                    const Chip(label: Text('In review')),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Posted ${relativeTime(createdAt)} ago',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        _CommentCountChip(count: commentCount),
      ],
    );
  }
}

/// Quiet replacement for the vote control: conversation is the only signal a
/// post carries now.
class _CommentCountChip extends StatelessWidget {
  const _CommentCountChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: ShukColors.field,
        borderRadius: ShukRadius.pill,
        border: Border.all(color: ShukColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
                Icon(
            Icons.mode_comment_outlined,
            size: 14,
            color: ShukColors.inkMuted,
          ),
          const SizedBox(width: 5),
          Text(
            compactCount(count),
            style:       TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: ShukColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineLinkHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
              Icon(Icons.link_rounded, size: 15, color: ShukColors.brand),
        const SizedBox(width: 6),
        Text(
          'Shared link',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ShukColors.brand.withValues(alpha: 0.88),
          ),
        ),
      ],
    );
  }
}

class _LinkPreview extends StatelessWidget {
  const _LinkPreview({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url);
    final host = uri?.host.replaceFirst('www.', '') ?? url;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: InkWell(
        borderRadius: ShukRadius.field,
        onTap: () => launchUrl(
          uri ?? Uri.parse(url),
          mode: LaunchMode.externalApplication,
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ShukColors.field,
            borderRadius: ShukRadius.field,
            border: Border.all(color: ShukColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ShukColors.brandSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child:       Icon(
                  Icons.link_rounded,
                  size: 18,
                  color: ShukColors.brand,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      host,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:       TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: ShukColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:       TextStyle(
                        fontSize: 12.5,
                        color: ShukColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
                    Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: ShukColors.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MediaStrip extends StatelessWidget {
  const _MediaStrip({required this.media});

  final List<Map<String, dynamic>> media;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        children: media
            .map(
              (m) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ClipRRect(
                  borderRadius: ShukRadius.card,
                  child: Image.network(
                    m['url'] as String? ?? '',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      height: 140,
                      color: ShukColors.field,
                      alignment: Alignment.center,
                      child:       Icon(
                        Icons.broken_image_outlined,
                        color: ShukColors.inkFaint,
                      ),
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _PollCard extends StatelessWidget {
  const _PollCard({required this.poll});

  final Map<String, dynamic>? poll;

  @override
  Widget build(BuildContext context) {
    final options = asMapList(poll?['options']);
    if (options.isEmpty) return const SizedBox.shrink();
    final total = options.fold<int>(0, (sum, o) => sum + asInt(o['voteCount']));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...options.map((o) {
            final count = asInt(o['voteCount']);
            final ratio = total == 0 ? 0.0 : count / total;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ClipRRect(
                borderRadius: ShukRadius.field,
                child: Stack(
                  children: [
                    Container(height: 42, color: ShukColors.field),
                    FractionallySizedBox(
                      widthFactor: ratio.clamp(0.02, 1),
                      child: Container(height: 42, color: ShukColors.brandSoft),
                    ),
                    Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              o['text'] as String? ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:       TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: ShukColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            compactCount(count),
                            style:       TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: ShukColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 4),
          Text(
            '$total ${total == 1 ? 'vote' : 'votes'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _CommentComposer extends StatelessWidget {
  const _CommentComposer({
    required this.controller,
    required this.focusNode,
    required this.posting,
    required this.username,
    required this.avatarUrl,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool posting;
  final String? username;
  final String? avatarUrl;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration:       BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ShukColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: UserAvatar(
                  username: username,
                  imageUrl: avatarUrl,
                  size: 34,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Add a comment',
                    filled: true,
                    fillColor: ShukColors.field,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: ShukRadius.pill,
                      borderSide:       BorderSide(color: ShukColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: ShukRadius.pill,
                      borderSide:       BorderSide(color: ShukColors.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: ShukRadius.pill,
                      borderSide:       BorderSide(
                        color: ShukColors.brand,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              SizedBox(
                width: 44,
                height: 44,
                child: FilledButton(
                  onPressed: posting ? null : onSubmit,
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(44, 44),
                    shape: const CircleBorder(),
                  ),
                  child: posting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.arrow_upward_rounded, size: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One comment plus its reconstructed replies.
class _CommentNode {
  _CommentNode(this.comment, this.depth);

  final Map<String, dynamic> comment;
  final int depth;
  final List<_CommentNode> children = [];

  List<Widget> build(BuildContext context) {
    final body = comment['body'] as String? ?? '';
    final isDeleted = body == '[deleted]';
    final createdAt = comment['createdAt'] as String?;
    final edited = comment['editedAt'] != null;
    // The API stamps each comment with the author's name so the byline can
    // lead somewhere; removed comments deliberately lose it.
    final author = isDeleted ? null : comment['authorUsername'] as String?;
    final authorAvatarUrl =
        isDeleted ? null : comment['authorAvatarUrl'] as String?;
    final byline = isDeleted
        ? '[removed]'
        : '${relativeTime(createdAt)} ago${edited ? ' · edited' : ''}';
    final openProfile = author == null
        ? null
        : () => context.push('/u/$author');

    return [
      Container(
        margin: EdgeInsets.fromLTRB(16 + depth * 14.0, 4, 16, 4),
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        decoration: BoxDecoration(
          color: depth > 0 ? ShukColors.field : ShukColors.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: depth > 0
                ? ShukColors.line
                : ShukColors.line.withValues(alpha: 0.9),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              borderRadius: ShukRadius.pill,
              onTap: openProfile,
              child: UserAvatar(
                username: author,
                imageUrl: authorAvatarUrl,
                size: depth > 0 ? 24 : 30,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (author != null) ...[
                        Flexible(
                          child: InkWell(
                            borderRadius: ShukRadius.field,
                            onTap: openProfile,
                            child: Text(
                              'u/$author',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:       TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: ShukColors.ink,
                              ),
                            ),
                          ),
                        ),
                              Text(
                          ' · ',
                          style: TextStyle(
                            fontSize: 13,
                            color: ShukColors.inkFaint,
                          ),
                        ),
                      ],
                      Text(
                        byline,
                        style:       TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ShukColors.inkFaint,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: isDeleted ? ShukColors.inkFaint : ShukColors.ink,
                      fontStyle: isDeleted
                          ? FontStyle.italic
                          : FontStyle.normal,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ...children.expand((c) => c.build(context)),
    ];
  }
}

/// Rebuilds the tree the API flattens.
///
/// Each root comment carries a `replies` array holding *every* descendant in
/// `path` order, so descendants are re-parented using `parentId`. An orphaned
/// reply (parent not in the array) is attached to the root rather than dropped.
List<_CommentNode> _buildCommentTree(List<Map<String, dynamic>> data) {
  final roots = <_CommentNode>[];
  final byId = <String, _CommentNode>{};

  for (final raw in data) {
    final node = _CommentNode(raw, 0);
    roots.add(node);
    byId[raw['id'] as String? ?? ''] = node;

    for (final replyRaw in asMapList(raw['replies'])) {
      final depth = asInt(replyRaw['depth'], 1);
      final reply = _CommentNode(replyRaw, depth);
      byId[replyRaw['id'] as String? ?? ''] = reply;
      final parentId = replyRaw['parentId'] as String?;
      final parent = parentId == null ? null : byId[parentId];
      (parent ?? node).children.add(reply);
    }
  }

  // Replies were appended in `path` order, which is already pre-order, but sort
  // defensively so nesting never depends on response ordering.
  void sortRec(List<_CommentNode> nodes) {
    nodes.sort(
      (a, b) => a.comment['createdAt'].toString().compareTo(
        b.comment['createdAt'].toString(),
      ),
    );
    for (final n in nodes) {
      sortRec(n.children);
    }
  }

  sortRec(roots);
  return roots;
}
