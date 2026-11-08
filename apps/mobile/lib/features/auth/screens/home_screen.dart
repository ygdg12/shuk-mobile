import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api_error.dart';
import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_carousel.dart';
import '../../../core/ui/shuk_logo.dart';
import '../../../core/ui/shuk_pill_tabs.dart';
import '../../../core/ui/shuk_post_card.dart';
import '../../../core/ui/shuk_skeleton.dart';
import '../../../core/ui/states.dart';
import '../../../core/ui/user_avatar.dart';
import '../../ads/ads_repository.dart';
import '../../feed/feed_repository.dart';
import '../session.dart';
import '../widgets/sign_in_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _kinds = {'home': 'For you', 'popular': 'Popular', 'new': 'New'};
  static const _kindIcons = [
    Icons.auto_awesome_rounded,
    Icons.local_fire_department_rounded,
    Icons.bolt_rounded,
  ];

  String _kind = 'home';
  List<Map<String, dynamic>> _posts = [];
  List<AdSlide> _ads = const [];
  String? _nextCursor;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadAds();
  }

  Future<void> _loadAds() async {
    try {
      final ads = await ref.read(adsRepositoryProvider).fetch();
      if (!mounted) return;
      setState(() => _ads = ads);
    } catch (_) {
      // The static slides below are the fallback whenever the feed of ads is
      // unreachable, so a fetch failure needs no user-visible handling.
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(feedRepositoryProvider).fetch(kind: _kind);
      if (!mounted) return;
      setState(() {
        _posts = asMapList(page['data']);
        _nextCursor = page['nextCursor'] as String?;
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = describeError(e, fallback: 'Could not load the feed'),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    final cursor = _nextCursor;
    if (cursor == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref
          .read(feedRepositoryProvider)
          .fetch(kind: _kind, cursor: cursor);
      if (!mounted) return;
      setState(() {
        _posts = [..._posts, ...asMapList(page['data'])];
        _nextCursor = page['nextCursor'] as String?;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load more posts')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _logout() async {
    await ref.read(sessionProvider.notifier).signOut();
    if (mounted) context.go('/login');
  }

  void _openNotifications(SessionState session) {
    if (!requireRegistered(context, session,
        action: 'see your notifications')) {
      return;
    }
    context.push('/notifications');
  }

  void _openChats(SessionState session) {
    if (!requireRegistered(context, session, action: 'use chat')) {
      return;
    }
    context.push('/chats');
  }

  /// The hero slides shown under the app bar. When the admin portal has
  /// published ads they take over the carousel (image, caption, per-slide
  /// duration and optional tap-through URL); otherwise a branded default set
  /// keeps the strip alive.
  List<ShukCarouselSlide> _slides(BuildContext context) {
    if (_ads.isNotEmpty) {
      return _ads.map((ad) {
        final link = ad.linkUrl;
        return ShukCarouselSlide(
          eyebrow: 'SPONSORED',
          title: ad.title,
          subtitle: ad.subtitle?.isNotEmpty == true
              ? ad.subtitle!
              : 'Tap for details',
          icon: Icons.campaign_outlined,
          colors: const [ShukColors.brand, ShukColors.brandDark],
          imageUrl: ad.imageUrl,
          duration: Duration(seconds: ad.durationSeconds),
          onTap: link == null || link.isEmpty
              ? null
              : () => launchUrl(
                    Uri.parse(link),
                    mode: LaunchMode.externalApplication,
                  ),
        );
      }).toList();
    }

    return [
      ShukCarouselSlide(
        eyebrow: 'DISCOVER',
        title: 'Find your people',
        subtitle: 'Explore communities built around what you love.',
        icon: Icons.explore_outlined,
        colors: const [ShukColors.brand, ShukColors.brandDark],
        onTap: () => context.go('/communities'),
      ),
      ShukCarouselSlide(
        eyebrow: 'SEARCH',
        title: 'Everything, one search',
        subtitle: 'Communities, posts and comments in a single place.',
        icon: Icons.search_rounded,
        colors: const [Color(0xFF0EA5E9), Color(0xFF0369A1)],
        onTap: () => context.go('/search'),
      ),
      ShukCarouselSlide(
        eyebrow: 'JOIN IN',
        title: 'Add your voice',
        subtitle: 'Comment, share and shape the conversation.',
        icon: Icons.forum_rounded,
        colors: const [ShukColors.positive, Color(0xFF047857)],
        onTap: () => context.go('/communities'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    return Scaffold(
      appBar: AppBar(
        title: const ShukLogo(size: 30),
        actions: [
          IconButton(
            tooltip: 'Chats',
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            onPressed: () => _openChats(session),
          ),
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => _openNotifications(session),
          ),
          if (session.isRegistered)
            PopupMenuButton<String>(
              tooltip: 'More',
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (v) {
                if (v == 'logout') _logout();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'logout', child: Text('Sign out')),
              ],
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _GreetingHeader(
            session: session,
            onDiscover: () => context.go('/communities'),
          ),
          const SizedBox(height: 14),
          ShukCarousel(slides: _slides(context)),
          if (!session.canParticipate)
            _GuestBanner(isGuest: session.isGuest),
          ShukPillTabs(
            labels: _kinds.values.toList(),
            selected: _kinds.keys.toList().indexOf(_kind),
            icons: _kindIcons,
            onChanged: (i) {
              setState(() => _kind = _kinds.keys.elementAt(i));
              _load();
            },
          ),
          const Divider(height: 1),
          Expanded(child: _body(session)),
        ],
      ),
    );
  }

  Widget _body(SessionState session) {
    if (_loading && _posts.isEmpty) {
      return const ShukSkeletonList(count: 4, top: 10);
    }
    if (_error != null && _posts.isEmpty) {
      return ErrorView(message: _error!, onRetry: _load);
    }
    if (_posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.07),
            EmptyState(
              icon: _kind == 'home'
                  ? Icons.forum_outlined
                  : Icons.inbox_outlined,
              title: _kind == 'home'
                  ? 'Your feed is quiet'
                  : 'Nothing here yet',
              message: _kind == 'home'
                  ? 'Join a community and its posts will show up here.'
                  : 'Published posts will appear in this feed.',
              action: TextButton.icon(
                onPressed: () => context.go('/communities'),
                icon: const Icon(Icons.explore_outlined, size: 17),
                label: const Text('Discover communities'),
              ),
            ),
          ],
        ),
      );
    }

    final hasMore = _nextCursor != null;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 4, bottom: 30),
        itemCount: _posts.length + (hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= _posts.length) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Center(
                child: _loadingMore
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      )
                    : OutlinedButton.icon(
                        onPressed: _loadMore,
                        icon: const Icon(Icons.expand_more_rounded, size: 18),
                        label: const Text('Load more'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(168, 44),
                        ),
                      ),
              ),
            );
          }
          final post = _posts[i];
          return Padding(
            padding: postCardInset,
            child: ShukPostCard(
              post: post,
              onTap: () => context.push('/posts/${post['id']}'),
            ),
          );
        },
      ),
    );
  }
}

/// The personal welcome strip that turns a functional feed into a home.
class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({required this.session, required this.onDiscover});

  final SessionState session;
  final VoidCallback onDiscover;

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final name = session.displayName;
    final avatarName = session.isGuest ? 'guest' : session.username;
    final subtitle = session.isRegistered
        ? 'Here is what your communities are talking about.'
        : session.isGuest
        ? 'You are browsing anonymously — read along or join in.'
        : 'Sign in to follow communities and join the conversation.';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: ShukColors.surface,
        borderRadius: ShukRadius.card,
        border: Border.all(color: ShukColors.line),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [ShukColors.brand, ShukColors.brandDark],
              ),
              boxShadow: [
                BoxShadow(
                  color: ShukColors.brand.withValues(alpha: 0.22),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: UserAvatar(
                username: avatarName,
                imageUrl: session.avatarUrl,
                size: 42,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_greeting,',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: ShukColors.inkMuted,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        session.isRegistered ? 'u/$name' : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: ShukColors.ink,
                          letterSpacing: -0.35,
                        ),
                      ),
                    ),
                    if (session.isRegistered) ...[
                      const SizedBox(width: 6),
                      Container(
                        width: 16,
                        height: 16,
                        decoration: const BoxDecoration(
                          color: ShukColors.positive,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 11,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: ShukColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: ShukColors.brandSoft,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onDiscover,
              child: const Tooltip(
                message: 'Discover communities',
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(
                    Icons.explore_outlined,
                    size: 20,
                    color: ShukColors.brand,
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

/// Read-only strip shown above the feed while nobody is signed in, so the
/// browse-only state is explicit rather than looking like a broken feed.
class _GuestBanner extends ConsumerWidget {
  const _GuestBanner({required this.isGuest});

  final bool isGuest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: ShukColors.brandSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ShukColors.brand.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: ShukColors.brand.withValues(alpha: 0.18),
              ),
            ),
            child: const Icon(
              Icons.visibility_outlined,
              size: 16,
              color: ShukColors.brand,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isGuest
                  ? 'Browsing as guest — read only'
                  : 'Browsing as a visitor — read only',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: ShukColors.brandDark,
              ),
            ),
          ),
          TextButton(
            onPressed: () => showSignInSheet(context, action: 'join in'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(isGuest ? 'Upgrade' : 'Sign up'),
          ),
        ],
      ),
    );
  }
}
