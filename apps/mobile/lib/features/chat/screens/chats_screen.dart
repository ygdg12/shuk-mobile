import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/auto_refresh.dart';
import '../../../core/formatting.dart';
import '../../../core/realtime_client.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/shuk_pill_tabs.dart';
import '../../../core/ui/shuk_skeleton.dart';
import '../../../core/ui/states.dart';
import '../../../core/ui/user_avatar.dart';
import '../chat_repository.dart';

/// Landing page for chat: direct messages and rooms side by side.
///
/// Threads themselves are separate routes; this screen only lists them and
/// creates or joins new ones.
class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen>
    with SilentRefreshMixin {
  static const _tabs = ['Messages', 'Rooms'];
  static const _tabIcons = [
    Icons.chat_bubble_outline_rounded,
    Icons.meeting_room_outlined,
  ];

  int _tab = 0;

  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> _incomingRequests = [];
  List<Map<String, dynamic>> _outgoingRequests = [];
  bool _loading = true;
  String? _error;

  StreamSubscription<Map<String, dynamic>>? _requestEvents;

  @override
  void initState() {
    super.initState();
    _load();
    // A request can arrive while this screen is already up, so the list has
    // to react to the socket rather than wait for a pull-to-refresh.
    _requestEvents =
        ref.read(realtimeProvider).roomRequestEvents.listen(_onRoomRequest);
  }

  @override
  void dispose() {
    _requestEvents?.cancel();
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
        repo.listConversations(),
        repo.listRooms(),
        repo.listRoomRequests(),
      ]);
      if (!mounted) return;
      final requests = asMap(results[2]) ?? const {};
      setState(() {
        _conversations = asMapList(results[0]);
        _rooms = asMapList(results[1]);
        _incomingRequests = asMapList(requests['incoming']);
        _outgoingRequests = asMapList(requests['outgoing']);
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = describeError(e, fallback: 'Could not load chats'),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Future<void> silentRefresh() async {
    if (_loading) return;
    try {
      final repo = ref.read(chatRepositoryProvider);
      final results = await Future.wait<Object>([
        repo.listConversations(),
        repo.listRooms(),
        repo.listRoomRequests(),
      ]);
      if (!mounted) return;
      final conversations = asMapList(results[0]);
      final rooms = asMapList(results[1]);
      final requests = asMap(results[2]) ?? const {};
      final incoming = asMapList(requests['incoming']);
      final outgoing = asMapList(requests['outgoing']);
      if (jsonDataEquals(_conversations, conversations) &&
          jsonDataEquals(_rooms, rooms) &&
          jsonDataEquals(_incomingRequests, incoming) &&
          jsonDataEquals(_outgoingRequests, outgoing) &&
          _error == null) {
        return;
      }
      setState(() {
        _conversations = conversations;
        _rooms = rooms;
        _incomingRequests = incoming;
        _outgoingRequests = outgoing;
        _error = null;
      });
    } catch (_) {}
  }

  void _onRoomRequest(Map<String, dynamic> event) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    switch (event['event']) {
      case 'created':
        final request = asMap(event['request']) ?? const {};
        final from = asMap(request['requester'])?['username'] as String?;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              from == null
                  ? 'Someone wants to create a room with you'
                  : 'u/$from wants to create a room with you',
            ),
          ),
        );
      case 'accepted':
        final name = asMap(event['room'])?['name'] as String?;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              name == null
                  ? 'Your room request was accepted'
                  : 'Your room request was accepted — “$name” is ready',
            ),
          ),
        );
      case 'declined':
        final who = event['username'] as String?;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              who == null
                  ? 'Your room request was declined'
                  : 'u/$who declined your room request',
            ),
          ),
        );
    }
    _load();
  }

  Future<void> _afterOpen(Future<dynamic> navigation) async {
    await navigation;
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: const Text('Messages'),
        actions: [
          if (_tab == 0)
            IconButton(
              tooltip: 'New message',
              icon: const Icon(Icons.edit_note_rounded, size: 26),
              onPressed: () => _showStartDmSheet(context),
            )
          else ...[
            IconButton(
              tooltip: 'Join with invite link',
              icon: const Icon(Icons.link_outlined),
              onPressed: () => _showJoinSheet(context),
            ),
            IconButton(
              tooltip: 'Create room',
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _showCreateRoomSheet(context),
            ),
          ],
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          ShukPillTabs(
            labels: _tabs,
            selected: _tab,
            icons: _tabIcons,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const Divider(height: 1),
          Expanded(child: _tab == 0 ? _messagesTab() : _roomsTab()),
        ],
      ),
    );
  }

  Widget _messagesTab() {
    if (_loading && _conversations.isEmpty && _error == null) {
      return ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 24),
        children: const [
          ShukPanelSkeleton(height: 82),
          ShukPanelSkeleton(height: 82),
          ShukPanelSkeleton(height: 82),
          ShukPanelSkeleton(height: 82),
        ],
      );
    }
    if (_error != null && _conversations.isEmpty) {
      return ErrorView(message: _error!, onRetry: _load);
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 28),
        children: [
          _TabIntro(
            icon: Icons.inbox_rounded,
            title: 'Your inbox',
            subtitle: _conversations.isEmpty
                ? 'Direct conversations will show up here.'
                : '${_conversations.length} '
                      '${_conversations.length == 1 ? 'conversation' : 'conversations'}',
            count: _conversations.length,
            accent: const Color(0xFF0EA5E9),
          ),
          if (_conversations.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: EmptyState(
                icon: Icons.forum_outlined,
                title: 'No conversations',
                message: 'Start one with someone by their username.',
                action: TextButton(
                  onPressed: () => _showStartDmSheet(context),
                  child: const Text('New message'),
                ),
              ),
            )
          else ...[
            const _SectionLabel(label: 'Recent'),
            ShukPanel(
              child: Column(
                children: [
                  for (var i = 0; i < _conversations.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 78),
                    _conversationTile(_conversations[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _conversationTile(Map<String, dynamic> conversation) {
    final peer = asMap(conversation['peer']) ?? const {};
    final username = peer['username'] as String?;
    final avatarUrl = peer['avatarUrl'] as String?;
    final lastAt = conversation['lastMessageAt'] as String?;
    return InkWell(
      onTap: () => _afterOpen(
        context.push(
          '/chats/dm/${conversation['id']}',
          extra: username,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
        child: Row(
          children: [
            UserAvatar(
              username: username,
              imageUrl: avatarUrl,
              size: 48,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          username ?? 'Unknown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:       TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: ShukColors.ink,
                            letterSpacing: -0.15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (lastAt != null)
                        Text(
                          relativeTime(lastAt),
                          style:       TextStyle(
                            fontSize: 12,
                            color: ShukColors.inkFaint,
                          ),
                        ),
                      const SizedBox(width: 8),
                      Container(
                        width: 8,
                        height: 8,
                        decoration:       BoxDecoration(
                          color: ShukColors.brand,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                            Icon(
                        Icons.schedule_rounded,
                        size: 12.5,
                        color: ShukColors.inkFaint,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          lastAt == null
                              ? 'No messages yet'
                              : 'Last activity ${relativeTime(lastAt)} ago',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:       TextStyle(
                            fontSize: 12.5,
                            color: ShukColors.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ShukColors.field,
                shape: BoxShape.circle,
                border: Border.all(color: ShukColors.line),
              ),
              child:       Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: ShukColors.inkFaint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roomsTab() {
    if (_loading &&
        _rooms.isEmpty &&
        _incomingRequests.isEmpty &&
        _outgoingRequests.isEmpty &&
        _error == null) {
      return ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 24),
        children: const [
          ShukPanelSkeleton(height: 82),
          ShukPanelSkeleton(height: 130),
          ShukPanelSkeleton(height: 82),
          ShukPanelSkeleton(height: 82),
        ],
      );
    }
    if (_error != null && _rooms.isEmpty) {
      return ErrorView(message: _error!, onRetry: _load);
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 28),
        children: [
          _TabIntro(
            icon: Icons.meeting_room_outlined,
            title: 'Your rooms',
            subtitle: _rooms.isEmpty
                ? 'Small, shared spaces for longer conversations.'
                : '${_rooms.length} '
                      '${_rooms.length == 1 ? 'room' : 'rooms'} · '
                      '${_incomingRequests.length} pending',
            count: _rooms.length,
            accent: ShukColors.positive,
          ),
          if (_incomingRequests.isNotEmpty) ...[
            const _SectionLabel(label: 'Needs your answer', accent: true),
            _incomingRequestsCard(),
          ],
          if (_outgoingRequests.isNotEmpty) ...[
            const _SectionLabel(label: 'Waiting on others'),
            _outgoingRequestsCard(),
          ],
          if (_rooms.isEmpty && _incomingRequests.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: EmptyState(
                icon: Icons.meeting_room_outlined,
                title: 'No rooms yet',
                message:
                    'Ask someone to approve a new room, or join with an invite link.',
                action: TextButton(
                  onPressed: () => _showCreateRoomSheet(context),
                  child: const Text('Create room'),
                ),
              ),
            )
          else if (_rooms.isNotEmpty) ...[
            const _SectionLabel(label: 'Rooms'),
            ShukPanel(
              child: Column(
                children: [
                  for (var i = 0; i < _rooms.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 78),
                    _roomTile(_rooms[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Requests waiting on *this* member: the only place the room can be born.
  Widget _incomingRequestsCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      decoration: BoxDecoration(
        color: ShukColors.brandSoft,
        borderRadius: ShukRadius.card,
        border: Border.all(
          color: ShukColors.brand.withValues(alpha: 0.20),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < _incomingRequests.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: ShukColors.brand.withValues(alpha: 0.12),
              ),
            _incomingRequestTile(_incomingRequests[i]),
          ],
        ],
      ),
    );
  }

  Widget _incomingRequestTile(Map<String, dynamic> request) {
    final requester = asMap(request['requester']) ?? const {};
    final username = requester['username'] as String?;
    final avatarUrl = requester['avatarUrl'] as String?;
    final name = request['name'] as String? ?? 'a room';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(
            username: username,
            imageUrl: avatarUrl,
            size: 44,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'u/${username ?? 'Someone'} wants “$name”',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:       TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                    color: ShukColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                      Text(
                  'Approve it and the room is created for you both.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: ShukColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            children: [
              _RoundAction(
                tooltip: 'Approve',
                icon: Icons.check_rounded,
                background: ShukColors.brand,
                foreground: Colors.white,
                onTap: () => _acceptRequest(request),
              ),
              const SizedBox(height: 6),
              _RoundAction(
                tooltip: 'Decline',
                icon: Icons.close_rounded,
                background: Colors.white,
                foreground: ShukColors.inkMuted,
                onTap: () => _declineRequest(request),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Requests this member sent that nobody has answered yet.
  Widget _outgoingRequestsCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      decoration: BoxDecoration(
        color: ShukColors.surface,
        borderRadius: ShukRadius.card,
        border: Border.all(color: ShukColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < _outgoingRequests.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 72),
            _outgoingRequestTile(_outgoingRequests[i]),
          ],
        ],
      ),
    );
  }

  Widget _outgoingRequestTile(Map<String, dynamic> request) {
    final invitee = asMap(request['invitee']) ?? const {};
    final username = invitee['username'] as String?;
    final name = request['name'] as String? ?? 'a room';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ShukColors.warningSoft,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: ShukColors.warning.withValues(alpha: 0.18),
              ),
            ),
            child:       Icon(
              Icons.hourglass_top_rounded,
              color: ShukColors.warning,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '“$name” — waiting on u/${username ?? 'them'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:       TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: ShukColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                      Text(
                  'Sent. Nothing exists until they approve.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
    );
  }

  Future<void> _acceptRequest(Map<String, dynamic> request) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final room = await ref
          .read(chatRepositoryProvider)
          .acceptRoomRequest(request['id'] as String);
      if (!mounted) return;
      await _afterOpen(
        context.push('/chats/room/${room['roomId']}', extra: room),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeError(e, fallback: 'Could not approve the request'),
          ),
        ),
      );
    }
  }

  Future<void> _declineRequest(Map<String, dynamic> request) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(chatRepositoryProvider)
          .declineRoomRequest(request['id'] as String);
      if (!mounted) return;
      await _load();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeError(e, fallback: 'Could not decline the request'),
          ),
        ),
      );
    }
  }

  Widget _roomTile(Map<String, dynamic> room) {
    final name = room['name'] as String? ?? 'Room';
    final description = (room['description'] as String? ?? '').trim();
    final isOwner = room['role'] == 'owner';
    final activity = room['lastActivityAt'] as String?;
    return InkWell(
      onTap: () => _afterOpen(
        context.push('/chats/room/${room['roomId']}', extra: room),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ShukColors.brandSoft,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: ShukColors.brand.withValues(alpha: 0.14),
                ),
              ),
              child:       Icon(
                Icons.meeting_room_outlined,
                color: ShukColors.brand,
                size: 22,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:       TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: ShukColors.ink,
                          ),
                        ),
                      ),
                      if (room['isPrivate'] == true) ...[
                        const SizedBox(width: 5),
                              Icon(
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: ShukColors.inkFaint,
                        ),
                      ],
                      if (isOwner) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: ShukColors.warningSoft,
                            borderRadius: ShukRadius.pill,
                          ),
                          child:       Text(
                            'Owner',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: ShukColors.warning,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description.isEmpty
                        ? (activity == null
                              ? 'No activity yet'
                              : 'Active ${relativeTime(activity)} ago')
                        : description,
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
            const SizedBox(width: 6),
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ShukColors.field,
                shape: BoxShape.circle,
                border: Border.all(color: ShukColors.line),
              ),
              child:       Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: ShukColors.inkFaint,
              ),
            ),
          ],
        ),
      ),
    );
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
            Text('New message', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Enter the username of the person you want to reach.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            TextField(
              controller: controller,
              autofocus: true,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Username'),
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
    final username = controller.text.trim();
    if (username.isEmpty) return;

    try {
      final conversation = await ref
          .read(chatRepositoryProvider)
          .startConversation(username);
      if (!context.mounted) return;
      await _afterOpen(
        context.push(
          '/chats/dm/${conversation['id']}',
          extra: asMap(conversation['peer'])?['username'] as String?,
        ),
      );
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

  Future<void> _showJoinSheet(BuildContext context) async {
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
            Text('Join a room', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Paste the invite link you were given.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            TextField(
              controller: controller,
              autofocus: true,
              autocorrect: false,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Invite link or token',
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Join'),
            ),
          ],
        ),
      ),
    );

    if (submitted != true) return;
    final raw = controller.text.trim();
    if (raw.isEmpty) return;

    try {
      final roomId = await ref
          .read(chatRepositoryProvider)
          .joinRoom(inviteTokenFrom(raw));
      if (!context.mounted) return;
      await _afterOpen(context.push('/chats/room/$roomId'));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(describeError(e, fallback: 'Could not join the room')),
        ),
      );
    }
  }

  Future<void> _showCreateRoomSheet(BuildContext context) async {
    final usernameController = TextEditingController();
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    var isPrivate = true;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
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
                'Pick who you want it with — they have to approve before the room exists.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              TextField(
                controller: usernameController,
                autofocus: true,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Private'),
                subtitle: const Text('Only people you invite can join'),
                value: isPrivate,
                onChanged: (v) => setSheetState(() => isPrivate = v),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Send request'),
              ),
            ],
          ),
        ),
      ),
    );

    if (submitted != true) return;
    final username = usernameController.text.trim();
    final name = nameController.text.trim();
    if (username.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Enter who you want to create it with')),
      );
      return;
    }
    if (name.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Give the room a name')),
      );
      return;
    }

    try {
      await ref.read(chatRepositoryProvider).createRoomRequest(
            username: username,
            name: name,
            description: descController.text.trim(),
            isPrivate: isPrivate,
          );
      if (!mounted) return;
      await _showRequestSent(username);
      if (!mounted) return;
      await _load();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            describeError(e, fallback: 'Could not send the request'),
          ),
        ),
      );
    }
  }

  Future<void> _showRequestSent(String username) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request sent'),
        content: Text(
          'u/$username has to approve before the room is created. '
          'It will appear here as soon as they do.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

class _TabIntro extends StatelessWidget {
  const _TabIntro({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.accent,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final int count;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: ShukRadius.card,
        border: Border.all(color: accent.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style:       TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.25,
                    color: ShukColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:       TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: ShukColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: accent.withValues(alpha: 0.18)),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
        ],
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
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 5),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: accent ? ShukColors.brand : ShukColors.inkFaint,
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.tooltip,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 18, color: foreground),
          ),
        ),
      ),
    );
  }
}
