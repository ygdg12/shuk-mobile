import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/states.dart';
import '../../notifications/notifications_controller.dart';
import '../chat_repository.dart';

/// Turns an invite link into membership, then hands over to the room.
///
/// The API's `POST /rooms/join?token=` consumes the token exactly once, so
/// this screen is deliberately a single action: it either succeeds and
/// navigates away, or it explains itself and offers another attempt.
class JoinRoomScreen extends ConsumerStatefulWidget {
  const JoinRoomScreen({super.key, required this.token});

  final String token;

  @override
  ConsumerState<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends ConsumerState<JoinRoomScreen> {
  bool _joining = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.token.isEmpty) {
      _error = 'This invite link is missing its token';
    } else {
      _join();
    }
  }

  Future<void> _join() async {
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      final room = await ref
          .read(chatRepositoryProvider)
          .joinRoom(widget.token);
      if (!mounted) return;
      final roomId = room['roomId'] as String?;
      if (roomId != null) {
        unawaited(
          ref
              .read(notificationsProvider.notifier)
              .markContextRead(roomId: roomId),
        );
      }
      context.go('/chats/room/${room['roomId']}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _joining = false;
        _error = describeError(e, fallback: 'Could not join the room');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const ShukBackButton(),
        title: const Text('Join room'),
      ),
      body: _joining
          ? const _JoinProgress(
              icon: Icons.meeting_room_rounded,
              title: 'Joining the room…',
              message: 'Checking your invite and adding you in.',
            )
          : ErrorView(message: _error ?? 'Could not join the room', onRetry: _join),
    );
  }
}

class _JoinProgress extends StatelessWidget {
  const _JoinProgress({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ShukColors.brandSoft,
                shape: BoxShape.circle,
                border: Border.all(
                  color: ShukColors.brand.withValues(alpha: 0.20),
                ),
              ),
              child: Icon(icon, color: ShukColors.brand, size: 28),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style:       TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: ShukColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style:       TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: ShukColors.inkMuted,
              ),
            ),
            const SizedBox(height: 22),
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
}
