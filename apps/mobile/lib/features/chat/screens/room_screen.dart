import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/auto_refresh.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/states.dart';
import '../../notifications/notifications_controller.dart';
import '../chat_controller.dart';
import '../chat_repository.dart';
import '../chat_thread.dart';

class RoomScreen extends ConsumerStatefulWidget {
  const RoomScreen({super.key, required this.roomId, this.room});

  final String roomId;

  /// Carried over from the list so the title paints immediately; the roster
  /// is still fetched because it cannot come from anywhere else.
  final Map<String, dynamic>? room;

  @override
  ConsumerState<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends ConsumerState<RoomScreen>
    with SilentRefreshMixin {
  Map<String, dynamic>? _room;
  Map<String, String> _names = const {};
  String? _error;

  @override
  Duration get silentRefreshInterval => const Duration(seconds: 2);

  @override
  Future<void> silentRefresh() async {
    try {
      final repo = ref.read(chatRepositoryProvider);
      final rooms = await repo.listRooms();
      if (!mounted) return;
      final match = rooms.where((r) => r['roomId'] == widget.roomId);
      if (match.isEmpty) {
        if (_error == null) {
          setState(() => _error = 'You are not a member of this room');
        }
        return;
      }
      final nextRoom = {...?_room, ...match.first};
      final members = await repo.roomMembers(widget.roomId);
      if (!mounted) return;
      final nextNames = {
        for (final m in members)
          if (m['username'] != null)
            m['userId'] as String: m['username'] as String,
      };
      if (jsonDataEquals(_room, nextRoom) &&
          jsonDataEquals(_names, nextNames) &&
          _error == null) {
        return;
      }
      setState(() {
        _room = nextRoom;
        _names = nextNames;
        _error = null;
      });
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _room = widget.room;
    _load();
  }

  bool get _isCreator => _room?['isCreator'] == true;

  String get _title => (_room?['name'] as String?) ?? 'Room';

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final repo = ref.read(chatRepositoryProvider);
      final rooms = await repo.listRooms();
      if (!mounted) return;
      final match = rooms.where((r) => r['roomId'] == widget.roomId);
      if (match.isEmpty) {
        // Not in our roster: either the room is gone or we already left.
        setState(() => _error = 'You are not a member of this room');
        return;
      }
      setState(() => _room = {...?_room, ...match.first});
      unawaited(
        ref
            .read(notificationsProvider.notifier)
            .markContextRead(roomId: widget.roomId),
      );

      final members = await repo.roomMembers(widget.roomId);
      if (!mounted) return;
      setState(() {
        _names = {
          for (final m in members)
            if (m['username'] != null)
              m['userId'] as String: m['username'] as String,
        };
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = describeError(e, fallback: 'Could not open the room'));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(leading: const ShukBackButton(), title: Text(_title)),
        body: ErrorView(message: _error!, onRetry: _load),
      );
    }
    if (_room == null) {
      return Scaffold(
        appBar: AppBar(leading: const ShukBackButton(), title: Text(_title)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ShukColors.brandSoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ShukColors.brand.withValues(alpha: 0.20),
                  ),
                ),
                child:       Icon(
                  Icons.forum_rounded,
                  color: ShukColors.brand,
                ),
              ),
              const SizedBox(height: 16),
                    Text(
                'Opening the room…',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ShukColors.inkMuted,
                ),
              ),
              const SizedBox(height: 18),
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            ],
          ),
        ),
      );
    }

    final memberCount = _names.length;
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_title, overflow: TextOverflow.ellipsis),
            if (memberCount > 0)
              Text(
                '$memberCount ${memberCount == 1 ? 'member' : 'members'}',
                style:       TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: ShukColors.inkMuted,
                ),
              ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Room options',
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (value) => _onMenu(value),
            itemBuilder: (_) => [
              if (_isCreator)
                const PopupMenuItem(
                  value: 'invite',
                  child: Text('Invite someone'),
                ),
              const PopupMenuItem(value: 'leave', child: Text('Leave room')),
              if (_isCreator)
                      PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete room',
                    style: TextStyle(color: ShukColors.negative),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ChatThreadView(
        target: ChatTarget.room(widget.roomId),
        names: _names,
        emptyMessage: 'Nobody has spoken yet. Start the conversation.',
      ),
    );
  }

  Future<void> _onMenu(String value) async {
    final repo = ref.read(chatRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      switch (value) {
        case 'invite':
          await _showInviteSheet();
        case 'leave':
          await repo.leaveRoom(widget.roomId);
          if (mounted) context.pop();
        case 'delete':
          final confirmed = await _confirmDelete();
          if (confirmed != true) return;
          await repo.deleteRoom(widget.roomId);
          if (mounted) context.pop();
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(describeError(e, fallback: 'That did not work'))),
      );
    }
  }

  Future<void> _showInviteSheet() async {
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
            Center(
              child: Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: ShukColors.line,
                  borderRadius: ShukRadius.pill,
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ShukColors.brandSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:       Icon(
                    Icons.person_add_alt_1_rounded,
                    color: ShukColors.brand,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Invite someone',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'They get an invite link in their notifications.',
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: controller,
              autofocus: true,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(Icons.alternate_email_rounded, size: 20),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.send_rounded, size: 18),
              label: const Text('Send invite'),
            ),
          ],
        ),
      ),
    );

    if (submitted != true) return;
    final username = controller.text.trim();
    if (username.isEmpty) return;

    try {
      final result = await ref
          .read(chatRepositoryProvider)
          .inviteToRoom(widget.roomId, username);
      final link = result['invitationLink'] as String?;
      if (!mounted || link == null) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Invite link'),
          content: SelectableText(link),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(describeError(e, fallback: 'Could not send the invite')),
        ),
      );
    }
  }

  Future<bool?> _confirmDelete() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this room?'),
        content: const Text(
          'Every message and invitation is removed immediately. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:       Text(
              'Delete',
              style: TextStyle(color: ShukColors.negative),
            ),
          ),
        ],
      ),
    );
  }
}
