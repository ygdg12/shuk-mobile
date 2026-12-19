import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/auto_refresh.dart';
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

class _UserProfileScreenState extends ConsumerState<UserProfileScreen>
    with SilentRefreshMixin {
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

  @override
  Future<void> silentRefresh() async {
    if (_loading) return;
    try {
      final p = await ref
          .read(usersRepositoryProvider)
          .profile(widget.username);
      if (!mounted) return;
      if (!jsonDataEquals(_profile, p) || _error != null) {
        setState(() {
          _profile = p;
          _error = null;
        });
      }
    } catch (_) {}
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
    final joined = relativeTime(profile['createdAt'] as String?);
    final themeColor = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ProfileHeader(
            bannerUrl: bannerUrl,
            avatar: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: themeColor,
                shape: BoxShape.circle,
              ),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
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
                  style: TextStyle(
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
                    style: TextStyle(
                      fontSize: 13,
                      color: ShukColors.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: _isSelf(session)
                ? OutlinedButton.icon(
                    onPressed: () => context.go('/profile'),
                    icon: const Icon(Icons.person_outline_rounded, size: 18),
                    label: const Text('This is you — open your profile'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      backgroundColor: themeColor.withValues(
                        alpha: isDark ? 0.14 : 0.08,
                      ),
                      foregroundColor: isDark ? Colors.white : themeColor,
                      side: BorderSide(
                        color: themeColor.withValues(
                          alpha: isDark ? 0.45 : 0.30,
                        ),
                      ),
                      shape: const RoundedRectangleBorder(
                        borderRadius: ShukRadius.pill,
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Space Grotesk',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy != null ? null : _message,
                          icon: _busy == 'message'
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.chat_bubble_rounded,
                                  size: 17,
                                ),
                          label: const Text(
                            'Send message',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            backgroundColor: themeColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: const RoundedRectangleBorder(
                              borderRadius: ShukRadius.pill,
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Space Grotesk',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy != null ? null : _createRoom,
                          icon: _busy == 'room'
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: themeColor,
                                  ),
                                )
                              : const Icon(
                                  Icons.groups_rounded,
                                  size: 18,
                                ),
                          label: const Text(
                            'Create a room',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            backgroundColor: themeColor.withValues(
                              alpha: isDark ? 0.14 : 0.08,
                            ),
                            foregroundColor:
                                isDark ? Colors.white : themeColor,
                            side: BorderSide(
                              color: themeColor.withValues(
                                alpha: isDark ? 0.45 : 0.30,
                              ),
                              width: 1.2,
                            ),
                            shape: const RoundedRectangleBorder(
                              borderRadius: ShukRadius.pill,
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Space Grotesk',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                            child:       Icon(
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
                          style:       TextStyle(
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
                              child:       Icon(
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}
