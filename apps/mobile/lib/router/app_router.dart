import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatting.dart';
import '../core/token_store.dart';
import '../core/ui/shuk_curved_nav_bar.dart';
import '../core/ui/states.dart';
import '../features/auth/screens/home_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/signup_flow_screen.dart';
import '../features/auth/screens/verify_email_screen.dart';
import '../features/auth/session.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/chat/screens/chats_screen.dart';
import '../features/chat/screens/dm_screen.dart';
import '../features/chat/screens/inbox_screen.dart';
import '../features/chat/screens/join_room_screen.dart';
import '../features/chat/screens/room_screen.dart';
import '../features/communities/screens/communities_screen.dart';
import '../features/communities/screens/community_detail_screen.dart';
import '../features/communities/screens/join_community_screen.dart';
import '../features/posts/screens/create_post_screen.dart';
import '../features/posts/screens/post_detail_screen.dart';
import '../features/preferences/screens/interests_screen.dart';
import '../features/users/screens/profile_screen.dart';
import '../features/users/screens/edit_profile_screen.dart';
import '../features/users/screens/settings_screen.dart';
import '../features/users/screens/user_profile_screen.dart';
import '../features/search/screens/search_screen.dart';
import '../features/notifications/notifications_controller.dart';
import '../features/notifications/screens/notifications_screen.dart';

/// Routes that only make sense while signed out. Everyone else may browse.
const _authPaths = {'/login', '/signup', '/verify-email'};

/// Routes that read or write personalised data.
const _registeredPaths = {'/notifications', '/inbox', '/interests'};

/// Same, for branches whose children carry path parameters — an exact match
/// would never see `/chats/room/abc`.
const _registeredPrefixes = {'/chats', '/rooms'};

/// Where signup sends a new member to pick interests, and where the profile's
/// editor lives. Nothing forces it — only the signup flow navigates here.
const _interestsPath = '/interests';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/login',
    redirect: (context, state) async {
      final location = state.matchedLocation;

      // Wait for the persisted session so a cold start cannot bounce a
      // signed-in user to the auth screen.
      final controller = ref.read(sessionProvider.notifier);
      await controller.restored;
      final session = ref.read(sessionProvider);

      final isAuthRoute = _authPaths.contains(location);
      final isOnboarding = location == '/onboarding';

      if (session.isRegistered) {
        if (isAuthRoute || isOnboarding) return '/home';
      } else {
        final hasSeenOnboarding =
            await secureStorage.read(key: 'has_seen_onboarding') == 'true';
        if (!hasSeenOnboarding) {
          return isOnboarding ? null : '/onboarding';
        }
        if (isOnboarding) return '/login';
        // Safety net for deep links: personalised screens are unreachable
        // without an account. In-app entry points show a prompt instead.
        if (_registeredPaths.contains(location) ||
            _registeredPrefixes.any(location.startsWith)) {
          return '/login';
        }
      }
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page not found')),
      body: ErrorView(
        message: 'We could not open this page. Please try again.',
        onRetry: () => context.go('/home'),
      ),
    ),
    routes: [
      GoRoute(
        path: '/onboarding',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const SignupFlowScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) =>
            VerifyEmailScreen(initialEmail: state.uri.queryParameters['email']),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: _interestsPath,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const InterestsScreen(),
      ),
      GoRoute(
        path: '/chats',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const ChatsScreen(),
        routes: [
          GoRoute(
            path: 'room/:id',
            builder: (_, state) => RoomScreen(
              roomId: state.pathParameters['id']!,
              room: asMap(state.extra),
            ),
          ),
          GoRoute(
            path: 'dm/:id',
            builder: (_, state) => DmScreen(
              conversationId: state.pathParameters['id']!,
              username: state.extra is String ? state.extra as String : null,
            ),
          ),
        ],
      ),
      GoRoute(
        // Invite links land here; the API route they name is a POST, so a
        // client has to open the link and replay it with the member's token.
        path: '/rooms/join',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) =>
            JoinRoomScreen(token: state.uri.queryParameters['token'] ?? ''),
      ),
      GoRoute(
        path: '/posts/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => PostDetailScreen(
          postId: state.pathParameters['id']!,
          focusComments: state.uri.queryParameters['focus'] == 'comments',
        ),
      ),
      GoRoute(
        // Anyone's profile, opened by tapping their name. Public read, so it
        // is deliberately not in [_registeredPaths]; the chat actions on it
        // gate themselves behind a registered session.
        path: '/u/:username',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) =>
            UserProfileScreen(username: state.pathParameters['username']!),
      ),
      GoRoute(
        // Community invite links land here. Declared above the shell branch so
        // `/communities/join` is not mistaken for a community named "join".
        path: '/communities/join',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => JoinCommunityScreen(
          token: state.uri.queryParameters['token'] ?? '',
        ),
      ),
      GoRoute(
        path: '/profile/edit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const SettingsScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => _AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/inbox',
                builder: (_, state) => InboxScreen(
                  initialTab: state.uri.queryParameters['tab'] == 'rooms'
                      ? 1
                      : 0,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/communities',
                builder: (_, _) => const CommunitiesScreen(),
                routes: [
                  GoRoute(
                    path: ':slug',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => CommunityDetailScreen(
                      slug: state.pathParameters['slug']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'create-post',
                        parentNavigatorKey: _rootNavigatorKey,
                        // Deep links and restored state have no `extra`, so
                        // send them back to the community instead of casting
                        // null to String.
                        redirect: (_, state) {
                          if (state.extra is String) return null;
                          return '/communities/${state.pathParameters['slug']}';
                        },
                        builder: (_, state) => CreatePostScreen(
                          slug: state.pathParameters['slug']!,
                          communityId: state.extra as String,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Bottom navigation shell holding the five top-level destinations.
class _AppShell extends ConsumerWidget {
  const _AppShell({required this.shell});

  final StatefulNavigationShell shell;

  void _go(int index) {
    // Tapping the active tab returns it to its root, matching platform norms.
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registered = ref.watch(sessionProvider.select((s) => s.isRegistered));
    final unread = registered
        ? ref.watch(notificationsProvider.select((state) => state.unreadCount))
        : 0;
    return Scaffold(
      body: shell,
      extendBody: true,
      bottomNavigationBar: ShukCurvedNavBar(
        currentIndex: shell.currentIndex,
        onTap: _go,
        items: [
          ShukNavItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home_rounded,
            label: 'Home',
          ),
          ShukNavItem(
            icon: Icons.mark_chat_unread_outlined,
            selectedIcon: Icons.mark_chat_unread_rounded,
            label: 'Inbox',
            badge: unread,
          ),
          ShukNavItem(
            icon: Icons.search_outlined,
            selectedIcon: Icons.search_rounded,
            label: 'Search',
          ),
          ShukNavItem(
            icon: Icons.groups_outlined,
            selectedIcon: Icons.groups_rounded,
            label: 'Communities',
          ),
          ShukNavItem(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
