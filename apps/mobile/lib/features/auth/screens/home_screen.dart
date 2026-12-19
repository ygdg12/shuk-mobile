import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api_error.dart';
import '../../../core/auto_refresh.dart';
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
import '../../notifications/notifications_controller.dart';
import '../session.dart';
import '../widgets/sign_in_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SilentRefreshMixin {
  static const _kinds = {
    'home': 'For You',
    'popular': 'Trending',
    'new': 'Latest',
  };

  String _kind = 'home';
  List<Map<String, dynamic>> _posts = [];
  List<AdSlide> _ads = const [];
  String? _nextCursor;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasLoadedMore = false;
  int _adsTick = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _loadAds();
  }

  @override
  Future<void> silentRefresh() async {
    if (_loading || _loadingMore) return;
    final kind = _kind;
    try {
      final page = await ref.read(feedRepositoryProvider).fetch(kind: kind);
      if (!mounted || kind != _kind) return;
      final fresh = asMapList(page['data']);
      final merged = mergeNewestPage(
        _posts,
        fresh,
        preserveTail: _hasLoadedMore,
      );
      final nextCursor =
          _hasLoadedMore ? _nextCursor : page['nextCursor'] as String?;
      if (!jsonDataEquals(_posts, merged) ||
          _nextCursor != nextCursor ||
          _error != null) {
        setState(() {
          _posts = merged;
          _nextCursor = nextCursor;
          _error = null;
        });
      }
    } catch (_) {}
    _adsTick = (_adsTick + 1) % 15;
    if (_adsTick == 0) {
      await _loadAds();
    }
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
    _hasLoadedMore = false;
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
      _hasLoadedMore = true;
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

  void _openNotifications(SessionState session) {
    if (!requireRegistered(context, session,
        action: 'see your notifications')) {
      return;
    }
    context.push('/notifications');
  }

  /// The hero slides shown under the app bar. Dynamically colored according
  /// to the active theme palette so theme changes update instantly.
  List<ShukCarouselSlide> _slides(BuildContext context, ShukPalette palette) {
    final primary = palette.brand;
    final secondary = palette.brandDark;
    final tertiary = Theme.of(context).colorScheme.secondary;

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
          colors: [primary, secondary],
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
        eyebrow: 'Ad',
        title: "You're not alone 💜",
        subtitle: 'Talk. Heal. Grow with Shuk.',
        icon: Icons.favorite_rounded,
        colors: [primary, secondary],
        ctaText: 'Join Now',
        onTap: () => context.go('/communities'),
      ),
      ShukCarouselSlide(
        eyebrow: 'Ad',
        title: 'Take a break\nYou deserve it. 💜',
        subtitle: 'Start small. Find your daily peace.',
        icon: Icons.spa_rounded,
        colors: [secondary, primary.withValues(alpha: 0.85)],
        ctaText: 'Start Journaling',
        onTap: () => context.go('/communities'),
      ),
      ShukCarouselSlide(
        eyebrow: 'DISCOVER',
        title: 'Find your peace',
        subtitle: 'Explore communities built around what you love.',
        icon: Icons.explore_outlined,
        colors: [primary, tertiary],
        ctaText: 'Explore',
        onTap: () => context.go('/communities'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final themeName = ref.watch(selectedThemeProvider);
    ref.watch(themeModeProvider);
    final palette = paletteByName(themeName) ?? appPalettes.first;
    final unread = session.isRegistered
        ? ref.watch(notificationsProvider.select((s) => s.unreadCount))
        : 0;
    // The first load can finish before a signup restores its session. Reload as
    // soon as the account changes so a new member gets their personalised feed.
    ref.listen(sessionProvider.select((s) => s.username), (_, _) => _load());
    return Scaffold(
      appBar: AppBar(
        title: const ShukLogo(size: 30),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: unread > 0
                ? Badge(
                    backgroundColor: palette.brand,
                    textColor: Colors.white,
                    label: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Icon(Icons.notifications_none_rounded),
                  )
                : const Icon(Icons.notifications_none_rounded),
            onPressed: () => _openNotifications(session),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14, left: 4),
            child: GestureDetector(
              onTap: () => context.go('/profile'),
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.brand, width: 1.5),
                ),
                child: UserAvatar(
                  username: session.isGuest ? 'guest' : session.username,
                  imageUrl: session.avatarUrl,
                  size: 30,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 8),
          ShukCarousel(
            key: ValueKey('carousel_${palette.name}_${Theme.of(context).brightness}'),
            slides: _slides(context, palette),
          ),
          _QuickPostBar(
            onTap: () {
              if (!requireRegistered(context, session, action: 'create a post')) {
                return;
              }
              context.go('/communities');
            },
          ),
          if (!session.canParticipate)
            _GuestBanner(isGuest: session.isGuest),
          ShukPillTabs(
            labels: _kinds.values.toList(),
            selected: _kinds.keys.toList().indexOf(_kind),
            onChanged: (i) {
              setState(() => _kind = _kinds.keys.elementAt(i));
              _load();
            },
          ),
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
              onComment: () => context.push('/posts/${post['id']}?focus=comments'),
            ),
          );
        },
      ),
    );
  }
}

/// Clean quick-post input bar matching the reference design
class _QuickPostBar extends StatelessWidget {
  const _QuickPostBar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Material(
        color: scheme.surface,
        borderRadius: ShukRadius.pill,
        elevation: 0,
        child: InkWell(
          borderRadius: ShukRadius.pill,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: ShukRadius.pill,
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: ShukColors.inkFaint,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Share your thoughts...',
                    style: TextStyle(
                      color: ShukColors.inkFaint,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.send_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surface,
              shape: BoxShape.circle,
              border: Border.all(
                color: scheme.primary.withValues(alpha: 0.22),
              ),
            ),
            child: Icon(
              Icons.visibility_outlined,
              size: 16,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isGuest
                  ? 'Browsing as guest — read only'
                  : 'Browsing as a visitor — read only',
              style:       TextStyle(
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
