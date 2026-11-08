import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/profile_banner.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/shuk_tag.dart';
import '../../../core/ui/states.dart';
import '../../../core/ui/user_avatar.dart';
import '../../auth/session.dart';
import '../../auth/widgets/sign_in_sheet.dart';
import '../../chat/chat_repository.dart';
import '../users_repository.dart';

/// Another member's public profile, reached by tapping their name anywhere
/// it appears — comments, post headers, chat. Carries the two ways of taking
/// the conversation further: a direct message, or a room built around them.
class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key, required this.username});

  final String username;

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  Map<String, dynamic>? _profile;
  String? _error;
  bool _loading = true;

  /// Which action is in flight, so only its own button shows a spinner.
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await ref
          .read(usersRepositoryProvider)
          .profile(widget.username);
      if (mounted) setState(() => _profile = p);
    } catch (e) {
      if (!mounted) return;
      setState(
        () =>
            _error = describeError(e, fallback: 'Could not load this profile'),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _isSelf(SessionState session) {
    final mine = session.username;
    return mine != null && mine.toLowerCase() == widget.username.toLowerCase();
  }

  Future<void> _message() async {
    final session = ref.read(sessionProvider);
    if (!requireRegistered(
      context,
      session,
      action: 'message u/${widget.username}',
    )) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = 'message');
    try {
      final conversation = await ref
          .read(chatRepositoryProvider)
          .startConversation(widget.username);
      if (!mounted) return;
      await context.push(
        '/chats/dm/${conversation['id']}',
        extra: widget.username,
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeError(e, fallback: 'Could not start the conversation'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _createRoom() async {
    final session = ref.read(sessionProvider);
    if (!requireRegistered(
      context,
      session,
      action: 'start a room with u/${widget.username}',
    )) {
      return;
    }

    final nameController = TextEditingController(
      text: '${session.username ?? 'You'} & ${widget.username}',
    );
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New room', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${widget.username} has to approve before the room exists.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            TextField(
              controller: nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Room name'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Send request'),
            ),
          ],
        ),
      ),
    );
    if (submitted != true) return;

    final name = nameController.text.trim();
    if (name.isEmpty) return;
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = 'room');
    try {
      await ref
          .read(chatRepositoryProvider)
          .createRoomRequest(
            username: widget.username,
            name: name,
            isPrivate: true,
          );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Request sent — u/${widget.username} must approve it before the room exists',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeError(e, fallback: 'Could not send the request'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watched, not read: if the session is downgraded while this screen is
    // open (expired refresh token), the action buttons have to fall back to
    // the sign-in gate without a manual rebuild.
    final session = ref.watch(sessionProvider);
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: Text('u/${widget.username}'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _body(session),
    );
  }

  Widget _body(SessionState session) {
    if (_loading && _profile == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _profile == null) {
      return ErrorView(message: _error!, onRetry: _load);
    }

    final profile = _profile ?? const {};
    final username = profile['username'] as String? ?? widget.username;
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
                Text(
                  'u/$username',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: ShukColors.ink,
                  ),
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
                const SizedBox(height: 16),
                if (tags.isNotEmpty)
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
                                Icons.sell_outlined,
                                size: 16,
                                color: ShukColors.brand,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Text(
                              'Special tags',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ShukTagWrap(tags: tags),
                      ],
                    ),
                  ),
                if (tags.isNotEmpty) const SizedBox(height: 16),
                if (_isSelf(session))
                  OutlinedButton.icon(
                    onPressed: () => context.go('/profile'),
                    icon: const Icon(Icons.person_outline_rounded, size: 18),
                    label: const Text('This is you — open your profile'),
                  )
                else ...[
                  FilledButton.icon(
                    onPressed: _busy != null ? null : _message,
                    icon: _busy == 'message'
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                    label: const Text('Send message'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy != null ? null : _createRoom,
                    icon: _busy == 'room'
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          )
                        : const Icon(Icons.groups_outlined, size: 18),
                    label: const Text('Create a room'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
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
