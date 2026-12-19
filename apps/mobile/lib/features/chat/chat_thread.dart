import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_error.dart';
import '../../core/app_lock.dart';
import '../../core/formatting.dart';
import '../../core/media_upload.dart';
import '../../core/theme.dart';
import '../../core/ui/states.dart';
import '../auth/session.dart';
import 'chat_controller.dart';
import 'chat_repository.dart';

const _emojiCategories = <({String label, List<String> emojis})>[
  (
    label: 'Smileys',
    emojis: [
      '😀', '😄', '😁', '😂', '🤣', '😊', '😇', '🥰',
      '😍', '😘', '😋', '😎', '🥳', '🤩', '🤔', '🤗',
      '😅', '😌', '😴', '🤯', '😢', '😭', '😤', '😡',
    ],
  ),
  (
    label: 'Reactions',
    emojis: [
      '👍', '👎', '👏', '🙌', '🤝', '🙏', '💪', '👀',
      '❤️', '🧡', '💛', '💚', '💙', '💜', '🖤', '💔',
      '🔥', '✨', '🎉', '🎊', '💯', '✅', '❌', '⚡',
    ],
  ),
  (
    label: 'Life',
    emojis: [
      '☀️', '🌙', '⭐', '🌈', '🌸', '🌿', '🍀', '☕',
      '🍵', '🍕', '🍔', '🍰', '🎵', '🎮', '📚', '💡',
    ],
  ),
];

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

class _ChatThreadViewState extends ConsumerState<ChatThreadView>
    with WidgetsBindingObserver {
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  Uint8List? _pendingImage;
  String? _pendingMime;
  String? _uploadedImageUrl;
  bool _uploadingImage = false;
  bool _showEmojiTray = false;
  int _emojiCategory = 0;

  /// Reversed list: scrolling "up" towards older messages grows `pixels`
  /// towards `maxScrollExtent`, which is where the next page lives.
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    _inputFocus.addListener(() {
      if (_inputFocus.hasFocus && _showEmojiTray && mounted) {
        setState(() => _showEmojiTray = false);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(ref.read(chatProvider(widget.target).notifier).catchUp());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _inputFocus.dispose();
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
    final bytes = _pendingImage;
    if (text.trim().isEmpty && bytes == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(chatProvider(widget.target).notifier);
    String? imageUrl;
    try {
      if (bytes != null) {
        if (_uploadedImageUrl == null) {
          setState(() => _uploadingImage = true);
          _uploadedImageUrl = await ref.read(chatRepositoryProvider).uploadImage(
                bytes: bytes,
                mimeType: _pendingMime ?? 'image/jpeg',
              );
        }
        imageUrl = _uploadedImageUrl;
      }
      final ok = await controller.send(text, imageUrl: imageUrl);
      if (!mounted) return;
      if (ok) {
        _input.clear();
        setState(() {
          _pendingImage = null;
          _pendingMime = null;
          _uploadedImageUrl = null;
          _uploadingImage = false;
          _showEmojiTray = false;
        });
        return;
      }
      final error = ref.read(chatProvider(widget.target)).sendError;
      messenger.showSnackBar(
        SnackBar(content: Text(error ?? 'Message not sent')),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(describeError(e, fallback: 'Image not sent'))),
      );
    } finally {
      if (mounted && _uploadingImage) {
        setState(() => _uploadingImage = false);
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await ref.read(appLockProvider.notifier).runWithoutRelock(
            () => ImagePicker().pickImage(
              source: source,
              maxWidth: 2048,
              imageQuality: 88,
            ),
          );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pendingImage = bytes;
        _pendingMime = detectImageMime(
          bytes,
          declaredMime: picked.mimeType,
          fileName: picked.name,
        );
        _uploadedImageUrl = null;
        _showEmojiTray = false;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Could not open your camera'
                : 'Could not open your photo library',
          ),
        ),
      );
    }
  }

  Future<void> _chooseImageSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Photo library'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null && mounted) {
      await _pickImage(source);
    }
  }

  void _insertEmoji(String emoji) {
    final text = _input.text;
    final selection = _input.selection;
    final start = selection.isValid ? selection.start.clamp(0, text.length) : text.length;
    final end = selection.isValid ? selection.end.clamp(0, text.length) : text.length;
    final safeStart = start <= end ? start : end;
    final safeEnd = start <= end ? end : start;
    _input.value = TextEditingValue(
      text: '${text.substring(0, safeStart)}$emoji${text.substring(safeEnd)}',
      selection: TextSelection.collapsed(offset: safeStart + emoji.length),
    );
    ref.read(chatProvider(widget.target).notifier).notifyTyping();
  }

  void _backspaceText() {
    final text = _input.text;
    if (text.isEmpty) return;
    final selection = _input.selection;
    final start = selection.isValid ? selection.start.clamp(0, text.length) : text.length;
    final end = selection.isValid ? selection.end.clamp(0, text.length) : text.length;
    if (start != end) {
      final low = start < end ? start : end;
      final high = start < end ? end : start;
      _input.value = TextEditingValue(
        text: '${text.substring(0, low)}${text.substring(high)}',
        selection: TextSelection.collapsed(offset: low),
      );
      return;
    }
    if (start == 0) return;
    final prefix = text.substring(0, start);
    final updatedPrefix = prefix.characters.skipLast(1).toString();
    _input.value = TextEditingValue(
      text: '$updatedPrefix${text.substring(start)}',
      selection: TextSelection.collapsed(offset: updatedPrefix.length),
    );
  }

  void _toggleEmojiTray() {
    if (!_showEmojiTray) {
      FocusScope.of(context).unfocus();
    } else {
      _inputFocus.requestFocus();
    }
    setState(() => _showEmojiTray = !_showEmojiTray);
  }

  void _openImageViewer(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: MediaQuery.of(ctx).padding.top + 8,
              right: 12,
              child: IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMessageActions(ChatMessage message) {
    final hasText = message.body.trim().isNotEmpty;
    final hasImage = message.imageUrl != null && message.imageUrl!.isNotEmpty;
    if (!hasText && !hasImage) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasText)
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
            if (hasImage)
              ListTile(
                leading: const Icon(Icons.fullscreen_rounded),
                title: const Text('View image'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openImageViewer(message.imageUrl!);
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
                          Icon(
                      Icons.error_outline_rounded,
                      size: 17,
                      color: ShukColors.negative,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.sendError!,
                        style:       TextStyle(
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
            groupStart: groupStart,
            groupEnd: groupEnd,
            showName: groupStart && !mine,
            showCaption: groupEnd,
            name: sender,
            // The byline leads to the sender's profile; mine never shows one.
            onNameTap: (sender == null || sender.isEmpty)
                ? null
                : () => context.push('/u/$sender'),
            onImageTap: message.imageUrl != null && message.imageUrl!.isNotEmpty
                ? () => _openImageViewer(message.imageUrl!)
                : null,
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
    final busy = state.sending || _uploadingImage;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final fieldColor = isDark
        ? scheme.surfaceContainerHighest.withValues(alpha: 0.65)
        : ShukColors.field;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.04),
              blurRadius: 18,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_pendingImage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: fieldColor,
                  borderRadius: ShukRadius.field,
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        _pendingImage!,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _uploadingImage
                                ? 'Uploading image…'
                                : 'Image attached',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          Text(
                            '${(_pendingImage!.length / 1024).ceil()} KB',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove image',
                      onPressed: busy
                          ? null
                          : () => setState(() {
                                _pendingImage = null;
                                _pendingMime = null;
                                _uploadedImageUrl = null;
                              }),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: _showEmojiTray ? 'Hide emojis' : 'Add emoji',
                  onPressed: _toggleEmojiTray,
                  icon: Icon(
                    _showEmojiTray
                        ? Icons.keyboard_alt_outlined
                        : Icons.emoji_emotions_outlined,
                  ),
                  color: _showEmojiTray
                      ? scheme.primary
                      : scheme.onSurface.withValues(alpha: 0.65),
                ),
                IconButton(
                  tooltip: 'Add image',
                  onPressed: busy ? null : _chooseImageSource,
                  icon: const Icon(Icons.image_outlined),
                  color: _pendingImage != null
                      ? scheme.primary
                      : scheme.onSurface.withValues(alpha: 0.65),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: TextField(
                    controller: _input,
                    focusNode: _inputFocus,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    onChanged: (_) =>
                        ref.read(chatProvider(widget.target).notifier).notifyTyping(),
                    decoration: InputDecoration(
                      hintText: 'Message…',
                      isDense: true,
                      filled: true,
                      fillColor: fieldColor,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: ShukRadius.pill,
                        borderSide: BorderSide(color: scheme.outlineVariant),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: ShukRadius.pill,
                        borderSide: BorderSide(color: scheme.outlineVariant),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: ShukRadius.pill,
                        borderSide: BorderSide(
                          color: scheme.primary,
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
                        color: scheme.primary.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: IconButton(
                    tooltip: 'Send',
                    onPressed: busy ? null : _send,
                    icon: busy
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
                      backgroundColor: scheme.primary,
                      disabledBackgroundColor: scheme.primary.withValues(
                        alpha: 0.6,
                      ),
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 44),
                    ),
                  ),
                ),
              ],
            ),
            if (_showEmojiTray) ...[
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: fieldColor,
                  borderRadius: ShukRadius.card,
                  border: Border.all(color: scheme.outlineVariant),
                ),
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (var i = 0; i < _emojiCategories.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text(_emojiCategories[i].label),
                                      selected: _emojiCategory == i,
                                      onSelected: (_) =>
                                          setState(() => _emojiCategory = i),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Backspace',
                          onPressed: _backspaceText,
                          icon: const Icon(Icons.backspace_outlined, size: 18),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 144,
                      child: GridView.extent(
                        maxCrossAxisExtent: 44,
                        mainAxisSpacing: 4,
                        crossAxisSpacing: 4,
                        children: [
                          for (final emoji
                              in _emojiCategories[_emojiCategory].emojis)
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => _insertEmoji(emoji),
                              child: Center(
                                child: Text(
                                  emoji,
                                  style: const TextStyle(fontSize: 22),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
                style:       TextStyle(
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
                child:       CircleAvatar(radius: 2, backgroundColor: ShukColors.inkMuted),
              ),
            );
          }),
        );
      },
    );
  }
}

bool _isPureShortEmoji(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.characters.length > 3) return false;
  if (RegExp(r'[A-Za-z0-9]').hasMatch(trimmed)) return false;
  return trimmed.runes.any((r) => r >= 0x2600);
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.showName,
    required this.showCaption,
    required this.onLongPress,
    this.groupStart = true,
    this.groupEnd = true,
    this.name,
    this.onNameTap,
    this.onImageTap,
  });

  final ChatMessage message;
  final bool mine;
  final bool groupStart;
  final bool groupEnd;
  final bool showName;
  final bool showCaption;
  final VoidCallback onLongPress;
  final String? name;
  final VoidCallback? onNameTap;
  final VoidCallback? onImageTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxBubbleWidth = (screenWidth * 0.74).clamp(180.0, 360.0);
    final mediaWidth = (screenWidth * 0.66).clamp(170.0, 260.0);
    final children = <Widget>[];
    final imageUrl = message.imageUrl;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final hasText = message.body.trim().isNotEmpty;
    final emojiOnly = !hasImage && _isPureShortEmoji(message.body);

    const outerRadius = Radius.circular(18);
    const innerRadius = Radius.circular(6);
    const tailRadius = Radius.circular(5);
    final bubbleRadius = BorderRadius.only(
      topLeft: mine ? outerRadius : (groupStart ? outerRadius : innerRadius),
      bottomLeft: mine ? outerRadius : (groupEnd ? tailRadius : innerRadius),
      topRight: mine ? (groupStart ? outerRadius : innerRadius) : outerRadius,
      bottomRight: mine ? (groupEnd ? tailRadius : innerRadius) : outerRadius,
    );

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
                    color: scheme.primary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    display.characters.first.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  display,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bubbleTextColor = mine ? scheme.onPrimary : scheme.onSurface;
    final bubbleBackground = mine
        ? scheme.primary
        : (isDark ? scheme.surfaceContainerHigh : scheme.surface);

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasImage)
          _BubbleImage(
            url: imageUrl,
            width: mediaWidth,
            mine: mine,
            borderRadius: BorderRadius.circular(14),
            onTap: onImageTap,
          ),
        if (hasText)
          Padding(
            padding: hasImage
                ? const EdgeInsets.fromLTRB(10, 7, 10, 6)
                : EdgeInsets.zero,
            child: Text(
              message.body,
              style: TextStyle(
                fontSize: emojiOnly ? 26 : 14.5,
                height: emojiOnly ? 1.15 : 1.38,
                fontWeight: emojiOnly ? FontWeight.w400 : FontWeight.w500,
                color: bubbleTextColor,
              ),
            ),
          ),
        if (!hasImage && !hasText)
          Text(
            'Attachment unavailable',
            style: TextStyle(
              fontSize: 13,
              fontStyle: FontStyle.italic,
              color: bubbleTextColor.withValues(alpha: 0.75),
            ),
          ),
      ],
    );

    children.add(
      Container(
        padding: hasImage
            ? const EdgeInsets.all(4)
            : emojiOnly
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 7)
                : const EdgeInsets.symmetric(horizontal: 14, vertical: 9.5),
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        decoration: BoxDecoration(
          color: bubbleBackground,
          borderRadius: bubbleRadius,
          border: mine ? null : Border.all(color: scheme.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: (mine ? scheme.primary : Colors.black).withValues(
                alpha: mine ? 0.14 : (isDark ? 0.14 : 0.04),
              ),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: hasImage ? SizedBox(width: mediaWidth, child: content) : content,
      ),
    );

    if (showCaption) {
      children.add(
        Padding(
          padding: EdgeInsets.only(
            left: mine ? 0 : 4,
            right: mine ? 4 : 0,
            top: 4,
          ),
          child: Text(
            _caption(),
            style: TextStyle(
              fontSize: 11,
              color: scheme.onSurface.withValues(alpha: 0.52),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onLongPress: onLongPress,
      child: Padding(
        padding: EdgeInsets.only(bottom: groupEnd ? 12 : 4),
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

class _BubbleImage extends StatefulWidget {
  const _BubbleImage({
    required this.url,
    required this.width,
    required this.mine,
    required this.borderRadius,
    this.onTap,
  });

  final String url;
  final double width;
  final bool mine;
  final BorderRadius borderRadius;
  final VoidCallback? onTap;

  @override
  State<_BubbleImage> createState() => _BubbleImageState();
}

class _BubbleImageState extends State<_BubbleImage> {
  int _attempt = 0;

  Future<void> _retry() async {
    await NetworkImage(widget.url).evict();
    if (!mounted) return;
    setState(() => _attempt++);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholderBg = widget.mine
        ? scheme.onPrimary.withValues(alpha: 0.14)
        : scheme.surfaceContainerHighest.withValues(alpha: 0.65);
    final indicatorColor = widget.mine ? scheme.onPrimary : scheme.primary;
    final failedFg =
        widget.mine ? scheme.onPrimary.withValues(alpha: 0.85) : scheme.onSurface.withValues(alpha: 0.65);

    return GestureDetector(
      onTap: widget.onTap,
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: widget.width,
            maxWidth: widget.width,
            minHeight: 130,
            maxHeight: 270,
          ),
          child: Image.network(
            widget.url,
            key: ValueKey('${widget.url}#$_attempt'),
            width: widget.width,
            fit: BoxFit.cover,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || frame != null) return child;
              return Container(
                width: widget.width,
                height: 185,
                color: placeholderBg,
                alignment: Alignment.center,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: indicatorColor,
                ),
              );
            },
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              final ratio = progress.expectedTotalBytes != null &&
                      progress.expectedTotalBytes! > 0
                  ? progress.cumulativeBytesLoaded /
                      progress.expectedTotalBytes!
                  : null;
              return Container(
                width: widget.width,
                height: 185,
                color: placeholderBg,
                alignment: Alignment.center,
                child: CircularProgressIndicator(
                  value: ratio,
                  strokeWidth: 2,
                  color: indicatorColor,
                ),
              );
            },
            errorBuilder: (_, _, _) => GestureDetector(
              onTap: _retry,
              child: Container(
                width: widget.width,
                height: 140,
                color: placeholderBg,
                padding: const EdgeInsets.all(12),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.broken_image_outlined, size: 28, color: failedFg),
                    const SizedBox(height: 6),
                    Text(
                      'Tap to retry image',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: failedFg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
