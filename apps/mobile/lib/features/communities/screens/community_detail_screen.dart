import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/auto_refresh.dart';
import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/shuk_post_card.dart';
import '../../../core/ui/shuk_skeleton.dart';
import '../../../core/ui/states.dart';
import '../../auth/session.dart';
import '../../auth/widgets/sign_in_sheet.dart';
import '../../posts/posts_repository.dart';
import '../communities_repository.dart';

class CommunityDetailScreen extends ConsumerStatefulWidget {
  const CommunityDetailScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<CommunityDetailScreen> createState() =>
      _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends ConsumerState<CommunityDetailScreen>
    with SilentRefreshMixin {
  Map<String, dynamic>? _community;
  List<Map<String, dynamic>> _posts = [];
  List<Map<String, dynamic>> _rules = [];
  bool _loading = true;
  String? _error;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Future<void> silentRefresh() async {
    if (_loading || _joining) return;
    try {
      final community = await ref
          .read(communitiesRepositoryProvider)
          .getBySlug(widget.slug);
      final posts = await ref
          .read(postsRepositoryProvider)
          .listByCommunity(community['id'] as String);
      if (!mounted) return;
      final nextPosts = asMapList(posts['data']);
      final nextRules = asMapList(community['rules']);
      if (jsonDataEquals(_community, community) &&
          jsonDataEquals(_posts, nextPosts) &&
          jsonDataEquals(_rules, nextRules) &&
          _error == null) {
        return;
      }
      setState(() {
        _community = community;
        _posts = nextPosts;
        _rules = nextRules;
        _error = null;
      });
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final community = await ref
          .read(communitiesRepositoryProvider)
          .getBySlug(widget.slug);
      final posts = await ref
          .read(postsRepositoryProvider)
          .listByCommunity(community['id'] as String);
      if (!mounted) return;
      setState(() {
        _community = community;
        _posts = asMapList(posts['data']);
        _rules = asMapList(community['rules']);
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = describeError(
          e,
          fallback: 'Could not load this community',
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _join() async {
    final community = _community;
    if (community == null || _joining) return;
    if (!requireRegistered(
      context,
      ref.read(sessionProvider),
      action: 'join this community',
    )) {
      return;
    }
    setState(() => _joining = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(communitiesRepositoryProvider)
          .join(community['id'] as String);
      await _load();
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Joined ${community['name']}')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(describeError(e, fallback: 'Could not join'))),
      );
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _invite() async {
    final community = _community;
    if (community == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final invite = await ref
          .read(communitiesRepositoryProvider)
          .createInvite(community['id'] as String);
      final link = invite['invitationLink'] as String? ?? '';
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Invite link'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Anyone with this link can join. It expires in 7 days.',
              ),
              const SizedBox(height: 12),
              SelectableText(link, style: const TextStyle(fontSize: 13)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: link));
                Navigator.pop(ctx);
                messenger.showSnackBar(
                  const SnackBar(content: Text('Invite link copied')),
                );
              },
              child: const Text('Copy'),
            ),
          ],
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeError(e, fallback: 'Could not create an invite'),
          ),
        ),
      );
    }
  }

  void _openCreatePost(Map<String, dynamic> community) {
    if (!requireRegistered(
      context,
      ref.read(sessionProvider),
      action: 'create a post here',
    )) {
      return;
    }
    context.push(
      '/communities/${widget.slug}/create-post',
      extra: community['id'],
    );
  }

  @override
  Widget build(BuildContext context) {
    final community = _community;
    final isMember = community?['isMember'] == true;

    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: Text(community?['name'] as String? ?? 'Community'),
        actions: [
          if (isMember && community != null)
            IconButton(
              tooltip: 'Create post',
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _openCreatePost(community),
            ),
          if (community?['isModerator'] == true)
            IconButton(
              tooltip: 'Invite people',
              icon: const Icon(Icons.person_add_alt_1_rounded),
              onPressed: _invite,
            ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: isMember && community != null
          ? FloatingActionButton.extended(
              onPressed: () => _openCreatePost(community),
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              elevation: 2,
              icon: const Icon(Icons.edit_rounded, size: 19),
              label: const Text('New post'),
            )
          : null,
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading && _community == null) {
      return ListView(
        padding: const EdgeInsets.only(top: 14, bottom: 32),
        children: const [
          ShukPanelSkeleton(height: 300),
          ShukPanelSkeleton(height: 120),
          ShukPostSkeleton(),
          ShukPostSkeleton(),
        ],
      );
    }
    if (_error != null && _community == null) {
      return ErrorView(message: _error!, onRetry: _load);
    }
    final community = _community!;
    final isMember = community['isMember'] == true;
    final allowed =
        (community['allowedPostTypes'] as List?)?.cast<String>() ?? const [];
    final isPrivate = community['visibility'] == 'private';

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(top: 14, bottom: 104),
        children: [
          _CommunityHero(
            community: community,
            isMember: isMember,
            isPrivate: isPrivate,
            allowed: allowed,
            joining: _joining,
            onJoin: _join,
            onInvite: community['isModerator'] == true ? _invite : null,
          ),
          if (_rules.isNotEmpty) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _RulesCard(rules: _rules),
            ),
          ],
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              children: [
                Text('Posts', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(width: 8),
                if (_posts.isNotEmpty)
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
                      '${_posts.length}',
                      style:       TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: ShukColors.inkMuted,
                      ),
                    ),
                  ),
                const Spacer(),
                      Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: ShukColors.inkFaint,
                ),
                const SizedBox(width: 4),
                      Text(
                  'Newest',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: ShukColors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          if (_posts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: EmptyState(
                icon: Icons.article_outlined,
                title: 'No posts yet',
                message: 'Be the first to post in this community.',
              ),
            )
          else
            ..._posts.indexed.map(
              (entry) => Padding(
                padding: postCardInset,
                child: ShukPostCard(
                  post: entry.$2,
                  showCommunity: false,
                  onTap: () => context.push('/posts/${entry.$2['id']}'),
                  onComment: () => context.push(
                    '/posts/${entry.$2['id']}?focus=comments',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CommunityHero extends StatelessWidget {
  const _CommunityHero({
    required this.community,
    required this.isMember,
    required this.isPrivate,
    required this.allowed,
    required this.joining,
    required this.onJoin,
    required this.onInvite,
  });

  final Map<String, dynamic> community;
  final bool isMember;
  final bool isPrivate;
  final List<String> allowed;
  final bool joining;
  final VoidCallback onJoin;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final name = community['name'] as String? ?? '';
    final slug = community['slug'] as String? ?? '';
    final description = (community['description'] as String? ?? '').trim();
    final iconUrl = (community['iconUrl'] as String? ?? '').trim();
    final bannerUrl = (community['bannerUrl'] as String? ?? '').trim();
    final postApproval = community['postApprovalRequired'] == true;
    final nsfw = community['nsfw'] == true;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: ShukColors.dark,
        boxShadow: [
          BoxShadow(
            color: ShukColors.dark.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (bannerUrl.isNotEmpty)
            Positioned.fill(
              child: Image.network(
                bannerUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          if (bannerUrl.isNotEmpty)
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xAA000000),
                ),
              ),
            )
          else ...[
            Positioned(
              right: -44,
              top: -58,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 32,
              bottom: -72,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ShukColors.brand.withValues(alpha: 0.14),
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CommunityIcon(name: name, iconUrl: iconUrl),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    borderRadius: ShukRadius.pill,
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    'c/$slug',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:       TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                      color: ShukColors.cream,
                                    ),
                                  ),
                                ),
                              ),
                              if (isPrivate) ...[
                                const SizedBox(width: 6),
                                      Icon(
                                  Icons.lock_outline_rounded,
                                  size: 14,
                                  color: ShukColors.cream,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              height: 1.12,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    description,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: ShukColors.cream.withValues(alpha: 0.78),
                    ),
                  ),
                ],
                if (allowed.isNotEmpty ||
                    isPrivate ||
                    postApproval ||
                    nsfw) ...[
                  const SizedBox(height: 13),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (isPrivate)
                        const _HeroChip(
                          icon: Icons.lock_outline_rounded,
                          label: 'Private',
                        ),
                      if (postApproval)
                        const _HeroChip(
                          icon: Icons.fact_check_outlined,
                          label: 'Posts reviewed',
                        ),
                      if (nsfw)
                        const _HeroChip(
                          icon: Icons.warning_amber_rounded,
                          label: 'NSFW',
                        ),
                      ...allowed.map(
                        (t) => _HeroChip(
                          icon: _typeIcon(t),
                          label: _typeLabel(t),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                if (isMember)
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: ShukColors.positive.withValues(alpha: 0.18),
                          borderRadius: ShukRadius.pill,
                          border: Border.all(
                            color: ShukColors.positive.withValues(alpha: 0.28),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 15,
                              color: Color(0xFF34D399),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'You are a member',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6EE7B7),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (onInvite != null)
                        _HeroGhostButton(
                          icon: Icons.person_add_alt_1_rounded,
                          label: 'Invite',
                          onTap: onInvite!,
                        ),
                    ],
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: joining ? null : onJoin,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        backgroundColor: ShukColors.brand,
                        foregroundColor: Colors.white,
                        shape: const RoundedRectangleBorder(
                          borderRadius: ShukRadius.field,
                        ),
                      ),
                      icon: joining
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.add_rounded, size: 19),
                      label: Text(joining ? 'Joining…' : 'Join community'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _typeLabel(String type) => switch (type) {
    'text' => 'Text',
    'link' => 'Links',
    'image' => 'Images',
    'video' => 'Video',
    'poll' => 'Polls',
    _ => type,
  };

  static IconData _typeIcon(String type) => switch (type) {
    'link' => Icons.link_rounded,
    'image' => Icons.image_rounded,
    'video' => Icons.play_circle_outline_rounded,
    'poll' => Icons.poll_rounded,
    _ => Icons.notes_rounded,
  };
}

class _CommunityIcon extends StatelessWidget {
  const _CommunityIcon({required this.name, required this.iconUrl});

  final String name;
  final String iconUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 54,
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ShukColors.brand,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: ShukColors.brand.withValues(alpha: 0.30),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: iconUrl.isNotEmpty
          ? Image.network(
              iconUrl,
              width: 54,
              height: 54,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _letter(),
            )
          : _letter(),
    );
  }

  Widget _letter() {
    return Text(
      name.isEmpty ? '?' : name[0].toUpperCase(),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 24,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: ShukRadius.pill,
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: ShukColors.cream),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: ShukColors.cream.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroGhostButton extends StatelessWidget {
  const _HeroGhostButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.10),
      borderRadius: ShukRadius.pill,
      child: InkWell(
        onTap: onTap,
        borderRadius: ShukRadius.pill,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: ShukRadius.pill,
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: ShukColors.cream),
              const SizedBox(width: 5),
              Text(
                label,
                style:       TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: ShukColors.cream,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.rules});

  final List<Map<String, dynamic>> rules;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: ShukRadius.card,
        border: Border.all(color: ShukColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                  Icons.gavel_rounded,
                  size: 16,
                  color: ShukColors.brand,
                ),
              ),
              const SizedBox(width: 9),
              Text(
                'Community rules',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              Text(
                '${rules.length}',
                style:       TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: ShukColors.inkFaint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...rules.indexed.map(
            (entry) => Padding(
              padding: EdgeInsets.only(
                bottom: entry.$1 == rules.length - 1 ? 0 : 11,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: ShukColors.field,
                      shape: BoxShape.circle,
                      border: Border.all(color: ShukColors.line),
                    ),
                    child: Text(
                      '${entry.$1 + 1}',
                      style:       TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: ShukColors.inkMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.$2['title'] as String? ?? '',
                          style:       TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: ShukColors.ink,
                          ),
                        ),
                        if ((entry.$2['body'] as String? ?? '')
                            .trim()
                            .isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            entry.$2['body'] as String,
                            style:       TextStyle(
                              fontSize: 13.5,
                              height: 1.45,
                              color: ShukColors.inkMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
