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

/// The app's inbox. Room requests live here because that is the only place a
/// member can answer them: accepting is what actually creates the room.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  static const _tabs = ['Requests', 'Notifications'];
  static const _tabIcons = [
    Icons.mark_chat_unread_outlined,
    Icons.notifications_none_rounded,
  ];

  int _tab = 0;
  List<Map<String, dynamic>> _incoming = [];
  List<Map<String, dynamic>> _outgoing = [];
  bool _loading = true;
  String? _error;
  String? _busyRequestId;

  StreamSubscription<Map<String, dynamic>>? _events;

  @override
  void initState() {
    super.initState();
    _load();
    _events = ref
        .read(realtimeProvider)
        .roomRequestEvents
        .listen((_) => _load());
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref.read(chatRepositoryProvider).listRoomRequests();
      if (!mounted) return;
      setState(() {
        _incoming = asMapList(result['incoming']);
        _outgoing = asMapList(result['outgoing']);
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = describeError(e, fallback: 'Could not load requests'),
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
        SnackBar(
          content: Text('Room “${room['name'] ?? 'created'}” is ready'),
        ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inbox'),
        actions: [
          IconButton(
            tooltip: 'Messages',
            icon: const Icon(Icons.chat_bubble_outline_rounded),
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
          Expanded(
            child: _tab == 0 ? _requestsTab() : const NotificationsView(),
          ),
        ],
      ),
    );
  }

  Widget _requestsTab() {
    if (_loading && _incoming.isEmpty && _outgoing.isEmpty) {
      return ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 110),
        children: const [
          ShukPanelSkeleton(height: 120),
          ShukPanelSkeleton(height: 96),
        ],
      );
    }
    if (_error != null && _incoming.isEmpty && _outgoing.isEmpty) {
      return ErrorView(message: _error!, onRetry: _load);
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(top: 12, bottom: 110),
        children: [
          ShukHeroPanel(
            eyebrow: 'INBOX',
            title: 'Room requests',
            subtitle: _incoming.isEmpty
                ? 'No invites waiting for you right now.'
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
          if (_incoming.isEmpty && _outgoing.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 28),
              child: EmptyState(
                icon: Icons.mark_email_read_outlined,
                title: 'All caught up',
                message:
                    'When someone asks to create a room with you, their request shows up here.',
                action: TextButton.icon(
                  onPressed: () => context.push('/chats'),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                  label: const Text('Open messages'),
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
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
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
        side:       BorderSide(color: ShukColors.line),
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
                        style:       TextStyle(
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
                        style:       TextStyle(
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
                style:       TextStyle(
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
                      side:       BorderSide(color: ShukColors.line),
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
        side:       BorderSide(color: ShukColors.line),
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
              child:       Icon(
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
                    style:       TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: ShukColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Waiting on ${username == null ? 'them' : 'u/$username'} '
                    'to accept',
                    style:       TextStyle(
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
