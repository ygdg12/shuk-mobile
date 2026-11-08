import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/profile_banner.dart';
import '../../../core/ui/shuk_avatar.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/shuk_tag.dart';
import '../../../core/ui/states.dart';
import '../../../core/ui/user_avatar.dart';
import '../../auth/session.dart';
import '../users_repository.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Map<String, dynamic>? _profile;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Personalised profile data needs an account; visitors and guests get the
    // signed-out view instead of a failed request.
    if (!ref.read(sessionProvider).isRegistered) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await ref.read(usersRepositoryProvider).me();
      if (!mounted) return;
      // Mirror the avatar onto the session so self-avatars update everywhere
      // the moment the profile is known.
      ref
          .read(sessionProvider.notifier)
          .setAvatarUrl(p['avatarUrl'] as String?);
      setState(() => _profile = p);
    } catch (e) {
      if (!mounted) return;
      setState(
        () =>
            _error = describeError(e, fallback: 'Could not load your profile'),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    await ref.read(sessionProvider.notifier).signOut();
    if (mounted) context.go('/login');
  }

  Future<void> _edit() async {
    final changed = await context.push<bool>('/profile/edit');
    if (changed == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    // The session restores asynchronously on a cold start, so the signed-out
    // view can be on screen a moment before we know who is signed in.
    ref.listen<SessionState>(sessionProvider, (prev, next) {
      if (next.isRegistered && prev?.isRegistered != true) _load();
    });
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: Text(session.isRegistered ? 'Profile' : 'Guest'),
        actions: [
          if (session.isRegistered)
            IconButton(
              tooltip: 'Edit profile',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _edit,
            ),
          if (session.isRegistered)
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _load,
            ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _body(session),
    );
  }

  Widget _body(SessionState session) {
    if (!session.isRegistered) return _signedOutView(session);
    if (_loading && _profile == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _profile == null) {
      return ErrorView(message: _error!, onRetry: _load);
    }

    // The API returns a bare { id } when the JWT carries no username claim,
    // so treat a missing username as a signed-in-but-unidentified session.
    final profile = _profile ?? const {};
    final username = profile['username'] as String?;
    final bio = (profile['bio'] as String? ?? '').trim();
    final avatarUrl = profile['avatarUrl'] as String?;
    final bannerUrl = profile['bannerUrl'] as String?;
    final tags = (profile['tags'] as List?) ?? const [];
    final karma = asInt(profile['karmaScore']);
    final joined = relativeTime(profile['createdAt'] as String?);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 6),
        children: [
          ProfileHeader(
            bannerUrl: bannerUrl,
            avatar: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [ShukColors.brand, ShukColors.brandDark],
                ),
                shape: BoxShape.circle,
              ),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: UserAvatar(
                  username: username,
                  imageUrl: avatarUrl,
                  size: 80,
                ),
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        username == null ? 'Signed in' : 'u/$username',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: ShukColors.ink,
                        ),
                      ),
                    ),
                    if (username != null) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: ShukColors.positiveSoft,
                          borderRadius: ShukRadius.pill,
                          border: Border.all(
                            color: ShukColors.positive.withValues(alpha: 0.18),
                          ),
                        ),
                        child: const Text(
                          'Member',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: ShukColors.positive,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (joined.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Joined $joined ago',
                    style: const TextStyle(
                      fontSize: 13,
                      color: ShukColors.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StatsPanel(
                  karma: compactCount(karma),
                  karmaLabel: karma == 1 ? 'karma point' : 'karma points',
                  tags: tags.length,
                ),
                const SizedBox(height: 16),
                ShukPanel(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.all(16),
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
                            child: const Icon(
                              Icons.person_outline_rounded,
                              size: 16,
                              color: ShukColors.brand,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Text(
                            'About',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (bio.isEmpty)
                        Text(
                          'No bio yet.',
                          style: Theme.of(context).textTheme.bodySmall,
                        )
                      else
                        Text(
                          bio,
                          style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.55,
                            color: ShukColors.inkMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ShukPanel(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: _TagsSection(tags: tags),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(
                    Icons.logout_rounded,
                    size: 18,
                    color: ShukColors.negative,
                  ),
                  label: const Text(
                    'Sign out',
                    style: TextStyle(color: ShukColors.negative),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: ShukColors.negativeBorder),
                    foregroundColor: ShukColors.negative,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Shown to visitors and guests. Guests keep the fixed "guest" identity;
  /// visitors are nudged to pick one.
  Widget _signedOutView(SessionState session) {
    const perks = <String>[
      'Create posts and comment',
      'Pick interests for a feed that fits you',
      'Join communities and follow people',
      'Save content and get notifications',
      'Manage your profile',
    ];

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [ShukColors.brand, ShukColors.brandDark],
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                right: -52,
                top: -64,
                child: Container(
                  width: 190,
                  height: 190,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: -64,
                bottom: -96,
                child: Container(
                  width: 210,
                  height: 210,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 30, 20, 30),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: ShukAvatar(username: 'guest', size: 78),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: ShukRadius.pill,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.visibility_outlined,
                            size: 12,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            session.isGuest ? 'GUEST MODE' : 'SIGNED OUT',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      session.isGuest ? 'guest' : 'Not signed in',
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      session.isGuest
                          ? 'You are browsing Shuk anonymously.'
                          : 'Create a free account to unlock the full experience.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => context.go('/signup'),
                  child: const Text('Create an account'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => context.go('/login'),
                  child: const Text('Sign in'),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: ShukPanel(
            margin: EdgeInsets.zero,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'An account unlocks',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 14),
                ...perks.map(
                  (perk) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: ShukColors.positive,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            perk,
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.4,
                              color: ShukColors.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TagsSection extends StatelessWidget {
  const _TagsSection({required this.tags});

  final List<dynamic> tags;

  @override
  Widget build(BuildContext context) {
    return Column(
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
              child: const Icon(
                Icons.sell_outlined,
                size: 16,
                color: ShukColors.brand,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'Special tags',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: () => context.push('/interests'),
              child: Text(tags.isEmpty ? 'Choose' : 'Edit'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (tags.isEmpty)
          Text(
            'Pick a few interests and they become tags on your profile.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          ShukTagWrap(tags: tags),
      ],
    );
  }
}

class _StatsPanel extends StatelessWidget {
  const _StatsPanel({
    required this.karma,
    required this.karmaLabel,
    required this.tags,
  });

  final String karma;
  final String karmaLabel;
  final int tags;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
      decoration: BoxDecoration(
        borderRadius: ShukRadius.card,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ShukColors.charcoal, ShukColors.dark],
        ),
        boxShadow: [
          BoxShadow(
            color: ShukColors.dark.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          _StatBlock(
            icon: Icons.local_fire_department_rounded,
            value: karma,
            label: karmaLabel,
          ),
          Container(
            width: 1,
            height: 64,
            color: Colors.white.withValues(alpha: 0.10),
          ),
          _StatBlock(
            icon: Icons.sell_outlined,
            value: '$tags',
            label: tags == 1 ? 'special tag' : 'special tags',
          ),
        ],
      ),
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ShukColors.brand.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: ShukColors.brand.withValues(alpha: 0.22),
              ),
            ),
            child: Icon(icon, size: 17, color: ShukColors.brand),
          ),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: ShukColors.cream.withValues(alpha: 0.68),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
