import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/formatting.dart';
import '../../core/theme.dart';
import '../../core/ui/states.dart';
import '../auth/session.dart';
import 'chat_controller.dart';

/// The message list and composer shared by room and DM threads.
///
/// The screen owning a thread supplies the app bar (and, for rooms, the
/// `senderId -> username` roster); everything that talks to the socket or the
/// API lives in [ChatController].
class ChatThreadView extends ConsumerStatefulWidget {
  const ChatThreadView({
    super.key,
    required this.target,
    this.names = const {},
    this.emptyMessage,
  });

  final ChatTarget target;

  /// Room messages carry only a sender id, so the roster is resolved by the
  /// screen before rendering. DMs are one-to-one and do not need it.
  final Map<String, String> names;

  final String? emptyMessage;

  @override
  ConsumerState<ChatThreadView> createState() => _ChatThreadViewState();
}

class _ChatThreadViewState extends ConsumerState<ChatThreadView> {
  final TextEditingController _input = TextEditingController();

  /// Reversed list: scrolling "up" towards older messages grows `pixels`
  /// towards `maxScrollExtent`, which is where the next page lives.
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 240) {
      unawaited(
        ref.read(chatProvider(widget.target).notifier).loadOlder(),
      );
    }
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    final ok = await ref.read(chatProvider(widget.target).notifier).send(text);
    if (!mounted) return;
    if (ok) {
      _input.clear();
      return;
    }
    final error = ref.read(chatProvider(widget.target)).sendError;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Message not sent')),
    );
  }

  void _showMessageActions(ChatMessage message) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy text'),
              onTap: () async {
                Navigator.pop(ctx);
                await Clipboard.setData(ClipboardData(text: message.body));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Message copied')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatProvider(widget.target));
    final myId = ref.watch(currentUserIdProvider).valueOrNull;

    return Column(
      children: [
        Expanded(child: _body(state, myId)),
        if (state.sendError != null)
          Material(
            color: ShukColors.negativeSoft,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 17,
                      color: ShukColors.negative,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.sendError!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: ShukColors.negative,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (state.typingUserId != null)
          _TypingRow(name: widget.names[state.typingUserId]),
        _composer(state),
      ],
    );
  }

  Widget _body(ChatState state, String? myId) {
    if (state.loading && state.messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null && state.messages.isEmpty) {
      return ErrorView(
        message: state.error!,
        onRetry: () => ref.read(chatProvider(widget.target).notifier).reload(),
      );
    }
    if (state.messages.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(chatProvider(widget.target).notifier).reload(),
        child: ListView(
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.15),
            EmptyState(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'No messages yet',
              message: widget.emptyMessage ?? 'Say something to get started.',
            ),
          ],
        ),
      );
    }

    final messages = state.messages;
    final controller = ref.read(chatProvider(widget.target).notifier);
    return RefreshIndicator(
      onRefresh: () => controller.reload(),
      child: ListView.builder(
        controller: _scroll,
        reverse: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        // One extra slot at the far (oldest) end for paging controls.
        itemCount: messages.length + 1,
        itemBuilder: (context, i) {
          if (i == messages.length) return _olderRow(state, controller);

          // Reversed list: index 0 is the newest message, so index i - 1 sits
          // below it and index i + 1 above it. A name belongs above the oldest
          // message of a run, a caption below the newest.
          final message = messages[messages.length - 1 - i];
          final mine = message.senderId == myId;

          final older = i + 1 < messages.length
              ? messages[messages.length - 1 - (i + 1)]
              : null;
          final newer = i > 0 ? messages[messages.length - 1 - (i - 1)] : null;

          final groupStart = older?.senderId != message.senderId;
          final groupEnd = newer?.senderId != message.senderId;

          final sender = mine ? null : widget.names[message.senderId];

          return _Bubble(
            message: message,
            mine: mine,
            showName: groupStart && !mine,
            showCaption: groupEnd,
            name: sender,
            // The byline leads to the sender's profile; mine never shows one.
            onNameTap: (sender == null || sender.isEmpty)
                ? null
                : () => context.push('/u/$sender'),
            onLongPress: () => _showMessageActions(message),
          );
        },
      ),
    );
  }

  /// The strip at the top of a reversed list: a spinner, a retry, or a nudge
  /// to fetch the next page once this end becomes visible.
  Widget _olderRow(ChatState state, ChatController controller) {
    if (state.loadingOlder) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 14),
        child: Center(
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (state.olderError != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Center(
          child: TextButton.icon(
            onPressed: controller.loadOlder,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(state.olderError!),
          ),
        ),
      );
    }
    if (!state.hasMore) return const SizedBox.shrink();
    // Visible and still more to load: ask for it after this frame rather than
    // fetching from inside `itemBuilder`.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.loadOlder();
    });
    return const SizedBox(height: 1);
  }

  Widget _composer(ChatState state) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: ShukColors.surface,
          border: const Border(top: BorderSide(color: ShukColors.line)),
          boxShadow: [
            BoxShadow(
              color: ShukColors.dark.withValues(alpha: 0.04),
              blurRadius: 18,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                onChanged: (_) =>
                    ref.read(chatProvider(widget.target).notifier).notifyTyping(),
                decoration: const InputDecoration(
                  hintText: 'Message…',
                  isDense: true,
                  filled: true,
                  fillColor: ShukColors.field,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: ShukRadius.pill,
                    borderSide: BorderSide(color: ShukColors.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: ShukRadius.pill,
                    borderSide: BorderSide(color: ShukColors.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: ShukRadius.pill,
                    borderSide: BorderSide(
                      color: ShukColors.brand,
                      width: 1.4,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: ShukColors.brand.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: IconButton(
                tooltip: 'Send',
                onPressed: state.sending ? null : _send,
                icon: state.sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.arrow_upward_rounded, size: 20),
                color: Colors.white,
                style: IconButton.styleFrom(
                  backgroundColor: ShukColors.brand,
                  disabledBackgroundColor: ShukColors.brand.withValues(
                    alpha: 0.6,
                  ),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingRow extends StatelessWidget {
  const _TypingRow({this.name});

  final String? name;

  @override
  Widget build(BuildContext context) {
    final who = (name == null || name!.isEmpty) ? 'Someone' : name!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: ShukColors.brandSoft,
            borderRadius: ShukRadius.pill,
            border: Border.all(
              color: ShukColors.brand.withValues(alpha: 0.18),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 20, height: 6, child: _PulsingDot()),
              const SizedBox(width: 8),
              Text(
                '$who is typing…',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ShukColors.brandDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three dots that take turns fading, so the row reads as activity rather
/// than as a spinner that never resolves.
class _PulsingDot extends StatefulWidget {
  const _PulsingDot();

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = (t - i * 0.2) % 1.0;
            final opacity = phase < 0.5 ? phase * 2 : (1 - phase) * 2;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Opacity(
                opacity: 0.25 + opacity * 0.75,
                child: const CircleAvatar(radius: 2, backgroundColor: ShukColors.inkMuted),
              ),
            );
          }),
        );
      },
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.showName,
    required this.showCaption,
    required this.onLongPress,
    this.name,
    this.onNameTap,
  });

  final ChatMessage message;
  final bool mine;
  final bool showName;
  final bool showCaption;
  final VoidCallback onLongPress;
  final String? name;
  final VoidCallback? onNameTap;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    if (showName) {
      final display = (name == null || name!.isEmpty) ? 'Member' : name!;
      children.add(
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 5),
          child: InkWell(
            borderRadius: ShukRadius.pill,
            onTap: onNameTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ShukColors.brandSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ShukColors.brand.withValues(alpha: 0.20),
                    ),
                  ),
                  child: Text(
                    display.characters.first.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: ShukColors.brandDark,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  display,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: ShukColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    children.add(
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        decoration: BoxDecoration(
          gradient: mine
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [ShukColors.brand, ShukColors.brandDark],
                )
              : null,
          color: mine ? null : ShukColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 5),
            bottomRight: Radius.circular(mine ? 5 : 18),
          ),
          border: mine ? null : Border.all(color: ShukColors.line),
          boxShadow: [
            BoxShadow(
              color: (mine ? ShukColors.brand : ShukColors.dark).withValues(
                alpha: mine ? 0.18 : 0.05,
              ),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Text(
          message.body,
          style: TextStyle(
            fontSize: 14.5,
            height: 1.4,
            fontWeight: FontWeight.w500,
            color: mine ? Colors.white : ShukColors.ink,
          ),
        ),
      ),
    );

    if (showCaption) {
      children.add(
        Padding(
          padding: EdgeInsets.only(
            left: mine ? 0 : 4,
            right: mine ? 4 : 0,
            top: 3,
          ),
          child: Text(
            _caption(),
            style: const TextStyle(
              fontSize: 11,
              color: ShukColors.inkFaint,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }

  String _caption() {
    final time = relativeTime(message.createdAt.toIso8601String());
    if (!mine) return time;
    final receipt = message.isRead ? 'Read' : 'Sent';
    return time.isEmpty ? receipt : '$receipt · $time';
  }
}
