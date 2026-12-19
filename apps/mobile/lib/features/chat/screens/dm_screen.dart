import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auto_refresh.dart';
import '../../../core/formatting.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/user_avatar.dart';
import '../../notifications/notifications_controller.dart';
import '../chat_controller.dart';
import '../chat_repository.dart';
import '../chat_thread.dart';

class DmScreen extends ConsumerStatefulWidget {
  const DmScreen({super.key, required this.conversationId, this.username});

  final String conversationId;

  /// Carried over from the conversation list so the header paints
  /// immediately; looked up when the route was opened from a notification.
  final String? username;

  @override
  ConsumerState<DmScreen> createState() => _DmScreenState();
}

class _DmScreenState extends ConsumerState<DmScreen> with SilentRefreshMixin {
  String? _username;
  String? _avatarUrl;
  String? _peerId;

  @override
  Duration get silentRefreshInterval => const Duration(seconds: 3);

  @override
  Future<void> silentRefresh() => _resolvePeer();

  @override
  void initState() {
    super.initState();
    _username = widget.username;
    // Always resolve: the roster keys off the peer's id, which the route
    // cannot carry, and it is what turns a bare "Member" byline into a name.
    _resolvePeer();
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(notificationsProvider.notifier)
          .markContextRead(conversationId: widget.conversationId);
    });
  }

  Future<void> _resolvePeer() async {
    try {
      final conversations = await ref
          .read(chatRepositoryProvider)
          .listConversations();
      if (!mounted) return;
      final match = conversations.where(
        (c) => c['id'] == widget.conversationId,
      );
      if (match.isEmpty) return;
      final peer = asMap(match.first['peer']);
      final nextPeerId = peer?['id'] as String? ?? _peerId;
      final nextUsername = peer?['username'] as String? ?? _username;
      final nextAvatar = peer?['avatarUrl'] as String? ?? _avatarUrl;
      if (nextPeerId == _peerId &&
          nextUsername == _username &&
          nextAvatar == _avatarUrl) {
        return;
      }
      setState(() {
        _peerId = nextPeerId;
        _username = nextUsername;
        _avatarUrl = nextAvatar;
      });
    } catch (_) {
      // The header is decoration; the thread itself loads independently.
    }
  }

  @override
  Widget build(BuildContext context) {
    final peerId = _peerId;
    final peerName = _username;
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: InkWell(
          borderRadius: ShukRadius.field,
          onTap: _username == null
              ? null
              : () => context.push('/u/$_username'),
          child: Row(
            children: [
              UserAvatar(
                username: _username,
                imageUrl: _avatarUrl,
                size: 32,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _username ?? 'Conversation',
                      overflow: TextOverflow.ellipsis,
                      style:       TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: ShukColors.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                          Text(
                      'Direct message',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: ShukColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: ChatThreadView(
        target: ChatTarget.dm(widget.conversationId),
        names: {
          if (peerId != null && peerName != null) peerId: peerName,
        },
        emptyMessage: 'Say hello — messages here are private to you two.',
      ),
    );
  }
}
