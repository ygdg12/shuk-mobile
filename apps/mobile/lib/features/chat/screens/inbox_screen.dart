import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/formatting.dart';
import '../../../core/realtime_client.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_hero_panel.dart';
import '../../../core/ui/shuk_pill_tabs.dart';
import '../../../core/ui/shuk_skeleton.dart';
import '../../../core/ui/states.dart';
import '../../../core/ui/user_avatar.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../chat_repository.dart';

/// The app's inbox screen. Shows pending room requests at the top, followed by
/// the user's active direct message conversations, with notifications in tab 1.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  static const _tabs = ['Messages', 'Notifications'];
  static const _tabIcons = [
    Icons.mark_chat_unread_outlined,
    Icons.notifications_none_rounded,
  ];

  int _tab = 0;
  List<Map<String, dynamic>> _incoming = [];
  List<Map<String, dynamic>> _outgoing = [];
  List<Map<String, dynamic>> _conversations = [];
  bool _loading = true;
  String? _error;
  String? _busyRequestId;

  StreamSubscription<Map<String, dynamic>>? _requestEvents;
  StreamSubscription<Map<String, dynamic>>? _messageEvents;

  @override
  void initState() {
    super.initState();
    _load();
    final realtime = ref.read(realtimeProvider);
    _requestEvents = realtime.roomRequestEvents.listen((_) => _load());
    _messageEvents = realtime.dmEvents.listen((_) => _load());
  }

  @override
  void dispose() {
    _requestEvents?.cancel();
    _messageEvents?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(chatRepositoryProvider);
      final results = await Future.wait<Object>([
        repo.listRoomRequests(),
        repo.listConversations().catchError((_) => <Map<String, dynamic>>[]),
      ]);
      if (!mounted) return;
      final reqMap = asMap(results[0]) ?? const {};
      setState(() {
        _incoming = asMapList(reqMap['incoming']);
        _outgoing = asMapList(reqMap['outgoing']);
        _conversations = asMapList(results[1]);
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = describeError(e, fallback: 'Could not load inbox'),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _accept(Map<String, dynamic> request) async {
    final id = request['id'] as String;
    setState(() => _busyRequestId = id);
    try {
      final room = await ref.read(chatRepositoryProvider).acceptRoomRequest(id);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Room “${room['name'] ?? 'created'}” is ready')),
      );
      final roomId = room['roomId'] as String?;
      if (roomId != null) {
        context.push('/chats/room/$roomId', extra: room);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              describeError(e, fallback: 'Could not accept the request'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyRequestId = null);
    }
  }

  Future<void> _decline(Map<String, dynamic> request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Decline this request?'),
        content: const Text(
          'The room will not be created and the other member will be told.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final id = request['id'] as String;
    setState(() => _busyRequestId = id);
    try {
      await ref.read(chatRepositoryProvider).declineRoomRequest(id);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              describeError(e, fallback: 'Could not decline the request'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyRequestId = null);
    }
  }

  Future<void> _showStartDmSheet(BuildContext context) async {
    final controller = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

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
            Text('New conversation', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Enter the username of the person you want to message.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            TextField(
              controller: controller,
              autofocus: true,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixText: '@',
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Start'),
            ),
          ],
        ),
      ),
    );

    if (submitted != true) return;
    final username = controller.text.trim().replaceAll('@', '');
    if (username.isEmpty) return;

    try {
      final conversation = await ref
          .read(chatRepositoryProvider)
          .startConversation(username);
      if (!context.mounted) return;
      await context.push(
        '/chats/dm/${conversation['id']}',
        extra: asMap(conversation['peer'])?['username'] as String? ?? username,
      );
      if (mounted) _load();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeError(e, fallback: 'Could not start the conversation'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inbox'),
        actions: [
          IconButton(
            tooltip: 'New conversation',
            icon: const Icon(Icons.edit_note_rounded, size: 26),
            onPressed: () => _showStartDmSheet(context),
          ),
          IconButton(
            tooltip: 'Rooms',
            icon: const Icon(Icons.meeting_room_outlined),
            onPressed: () => context.push('/chats'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          ShukPillTabs(
            labels: _tabs,
            icons: _tabIcons,
            selected: _tab,
            onChanged: (index) => setState(() => _tab = index),
          ),
          const Divider(height: 1),
          Expanded(child: _tab == 0 ? _inboxTab() : const NotificationsView()),
        ],
      ),
    );
  }

  Widget _inboxTab() {
    if (_loading &&
        _incoming.isEmpty &&
        _outgoing.isEmpty &&
        _conversations.isEmpty) {
      return ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 110),
        children: const [
          ShukPanelSkeleton(height: 120),
          ShukPanelSkeleton(height: 96),
          ShukPanelSkeleton(height: 82),
          ShukPanelSkeleton(height: 82),
        ],
      );
    }
    if (_error != null &&
        _incoming.isEmpty &&
        _outgoing.isEmpty &&
        _conversations.isEmpty) {
      return ErrorView(message: _error!, onRetry: _load);
    }

    final hasRequests = _incoming.isNotEmpty || _outgoing.isNotEmpty;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 110),
        children: [
          // 1. Room requests section AT THE TOP
          if (hasRequests) ...[
            ShukHeroPanel(
              eyebrow: 'ROOM REQUESTS',
              title: 'Room requests',
              subtitle: _incoming.isEmpty
                  ? 'Waiting on others to approve your requests.'
                  : '${_incoming.length} '
                        '${_incoming.length == 1 ? 'person is' : 'people are'} '
                        'waiting for your answer.',
              icon: Icons.mark_chat_unread_outlined,
            ),
            if (_incoming.isNotEmpty) ...[
              const _SectionLabel(label: 'Needs your answer', accent: true),
              for (final request in _incoming)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: _IncomingRequestCard(
                    request: request,
                    busy: _busyRequestId == request['id'],
                    onAccept: () => _accept(request),
                    onDecline: () => _decline(request),
                  ),
                ),
            ],
            if (_outgoing.isNotEmpty) ...[
              const _SectionLabel(label: 'Waiting on others'),
              for (final request in _outgoing)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: _OutgoingRequestCard(request: request),
                ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1, indent: 16, endIndent: 16),
          ],

          // 2. Direct Messages / Inbox Conversations below Room Requests
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
            child: Row(
              children: [
                Text(
                  'MESSAGES',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: ShukColors.inkMuted,
                  ),
                ),
                if (_conversations.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: ShukColors.brandSoft,
                      borderRadius: ShukRadius.pill,
                    ),
                    child: Text(
                      '${_conversations.length}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ShukColors.brand,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _showStartDmSheet(context),
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('New message'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
          if (_conversations.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
              child: EmptyState(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'No conversations yet',
                message: 'Start a private conversation with someone by their username.',
                action: FilledButton.icon(
                  onPressed: () => _showStartDmSheet(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Start chatting'),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ShukPanel(
                child: Column(
                  children: [
                    for (var i = 0; i < _conversations.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 74),
                      _conversationTile(_conversations[i]),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _conversationTile(Map<String, dynamic> conversation) {
    final peer = asMap(conversation['peer']) ?? const {};
    final username = peer['username'] as String?;
    final avatarUrl = peer['avatarUrl'] as String?;
    final lastAt = conversation['lastMessageAt'] as String?;
    final lastMsg = (conversation['lastMessage'] as String? ?? '').trim();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () async {
        await context.push('/chats/dm/${conversation['id']}', extra: username);
        if (mounted) _load();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            UserAvatar(username: username, imageUrl: avatarUrl, size: 48),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          username != null ? 'u/$username' : 'Unknown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : ShukColors.ink,
                          ),
                        ),
                      ),
                      if (lastAt != null)
                        Text(
                          relativeTime(lastAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: ShukColors.inkFaint,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          lastMsg.isNotEmpty
                              ? lastMsg
                              : (lastAt == null
                                    ? 'No messages yet'
                                    : 'Tap to view conversation'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? const Color(0xFFB9B4BF)
                                : ShukColors.inkMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: ShukColors.brand,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: isDark ? const Color(0xFFB9B4BF) : ShukColors.inkFaint,
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, this.accent = false});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          color: accent ? ShukColors.brand : ShukColors.inkMuted,
        ),
      ),
    );
  }
}

class _IncomingRequestCard extends StatelessWidget {
  const _IncomingRequestCard({
    required this.request,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
  });

  final Map<String, dynamic> request;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final requester = asMap(request['requester']) ?? const {};
    final username = requester['username'] as String?;
    final name = request['name'] as String? ?? 'a new room';
    final description = (request['description'] as String? ?? '').trim();

    return Material(
      color: ShukColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: BorderSide(color: ShukColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                UserAvatar(
                  username: username,
                  imageUrl: requester['avatarUrl'] as String?,
                  size: 42,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        username == null ? 'Someone' : 'u/$username',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: ShukColors.brand,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'wants to create “$name” with you',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          color: ShukColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: ShukColors.inkMuted,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onDecline,
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('Decline'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ShukColors.inkMuted,
                      side: BorderSide(color: ShukColors.line),
                      shape: const RoundedRectangleBorder(
                        borderRadius: ShukRadius.field,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy ? null : onAccept,
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Accept'),
                    style: FilledButton.styleFrom(
                      backgroundColor: ShukColors.brand,
                      shape: const RoundedRectangleBorder(
                        borderRadius: ShukRadius.field,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OutgoingRequestCard extends StatelessWidget {
  const _OutgoingRequestCard({required this.request});

  final Map<String, dynamic> request;

  @override
  Widget build(BuildContext context) {
    final invitee = asMap(request['invitee']) ?? const {};
    final username = invitee['username'] as String?;
    final name = request['name'] as String? ?? 'a new room';
    return Material(
      color: ShukColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: BorderSide(color: ShukColors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ShukColors.warningSoft,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.hourglass_top_rounded,
                color: ShukColors.warning,
                size: 20,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '“$name”',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: ShukColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Waiting on ${username == null ? 'them' : 'u/$username'} '
                    'to accept',
                    style: TextStyle(
                      fontSize: 12.5,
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
  }
}
