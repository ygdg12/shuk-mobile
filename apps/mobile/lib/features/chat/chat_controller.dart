import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_error.dart';
import '../../core/auto_refresh.dart';
import '../../core/realtime_client.dart';
import '../../core/token_store.dart';
import 'chat_repository.dart';

enum ChatKind { room, dm }

/// Identifies one thread.
///
/// Value equality so it can serve as a Riverpod family key — an identity-based
/// target would hand every rebuild a brand new controller.
@immutable
class ChatTarget {
  const ChatTarget.room(this.id) : kind = ChatKind.room;
  const ChatTarget.dm(this.id) : kind = ChatKind.dm;

  final ChatKind kind;
  final String id;

  @override
  bool operator ==(Object other) =>
      other is ChatTarget && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.imageUrl,
    this.readAt,
  });

  /// Reads either payload shape: rooms and DMs differ only in whether a
  /// `conversationId` and a `readAt` are present.
  factory ChatMessage.fromApi(Map<String, dynamic> json) {
    final rawImage = json['imageUrl'] ?? json['image_url'];
    final imageUrl = rawImage is String && rawImage.trim().isNotEmpty
        ? rawImage.trim()
        : null;
    return ChatMessage(
      id: json['id'] as String? ?? '',
      senderId: json['senderId'] as String? ?? '',
      body: json['body'] as String? ?? '',
      imageUrl: imageUrl,
      readAt: json['readAt'] as String?,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }

  final String id;
  final String senderId;
  final String body;
  final DateTime createdAt;
  final String? imageUrl;
  final String? readAt;

  bool get isRead => readAt != null;

  ChatMessage copyWith({String? readAt, String? imageUrl}) => ChatMessage(
        id: id,
        senderId: senderId,
        body: body,
        createdAt: createdAt,
        imageUrl: imageUrl ?? this.imageUrl,
        readAt: readAt ?? this.readAt,
      );
}

class ChatState {
  const ChatState({
    this.messages = const [],
    this.loading = true,
    this.error,
    this.sending = false,
    this.sendError,
    this.live = false,
    this.hasMore = true,
    this.loadingOlder = false,
    this.olderError,
    this.typingUserId,
  });

  final List<ChatMessage> messages;
  final bool loading;
  final String? error;
  final bool sending;
  final String? sendError;

  /// True while the socket has acknowledged `join` for this thread — only
  /// then does the server broadcast to us.
  final bool live;

  /// Whether an older page may still exist. Flipped off when a page comes
  /// back shorter than the one we asked for.
  final bool hasMore;

  final bool loadingOlder;

  /// Shown inline above the composer; it must never replace the thread, or
  /// paging back would blink the whole conversation away.
  final String? olderError;

  /// Who is composing right now, as a `userId`. Self-expiring on the
  /// receiving side — there is deliberately no "stopped typing" event that
  /// could be lost or arrive out of order.
  final String? typingUserId;

  bool get isEmpty => messages.isEmpty && !loading && error == null;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? loading,
    String? error,
    bool? sending,
    String? sendError,
    bool? live,
    bool? hasMore,
    bool? loadingOlder,
    String? olderError,
    String? typingUserId,
    bool clearError = false,
    bool clearSendError = false,
    bool clearOlderError = false,
    bool clearTypingUserId = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      sending: sending ?? this.sending,
      sendError: clearSendError ? null : (sendError ?? this.sendError),
      live: live ?? this.live,
      hasMore: hasMore ?? this.hasMore,
      loadingOlder: loadingOlder ?? this.loadingOlder,
      olderError: clearOlderError ? null : (olderError ?? this.olderError),
      typingUserId:
          clearTypingUserId ? null : (typingUserId ?? this.typingUserId),
    );
  }
}

/// One open thread: history from REST, live traffic from the socket.
///
/// Sending prefers the socket because that is what fans the message out to
/// everyone else in the same tick, and falls back to the REST route when the
/// ack comes back anything but `ok` — including `offline`. Both paths return
/// the same stored row, and broadcasts are de-duplicated by id, so the sender
/// never sees their own message twice.
class ChatController extends StateNotifier<ChatState> {
  ChatController({
    required this.target,
    required this.repository,
    required this.realtime,
  }) : super(const ChatState()) {
    _subscribe();
    _poller = SilentPoller(
      onRefresh: silentSync,
      shouldPoll: () => mounted && _loadedOnce && !state.loading && !state.loadingOlder,
    )..start();
    _load();
  }

  final ChatTarget target;
  final ChatRepository repository;
  final RealtimeClient realtime;

  StreamSubscription<Map<String, dynamic>>? _messages;
  StreamSubscription<Map<String, dynamic>>? _reads;
  StreamSubscription<Map<String, dynamic>>? _typing;
  StreamSubscription<RealtimeStatus>? _status;
  StreamSubscription<void>? _namespaceConnect;
  SilentPoller? _poller;
  Timer? _peerTypingTimer;

  bool _loadedOnce = false;
  bool _catchingUp = false;
  DateTime? _lastTypingSent;

  /// How many rows a single page asks for. Matches the API's per-route
  /// defaults so "did this page come back full?" stays meaningful.
  int get _pageSize => target.kind == ChatKind.room ? 200 : 100;

  /// Resolved once; read receipts are the only place the id is needed in the
  /// controller, and by the time a peer's `read` lands it will have settled.
  final Future<String?> _me = TokenStore.currentUserId();

  void _subscribe() {
    _messages = (target.kind == ChatKind.room
            ? realtime.roomEvents
            : realtime.dmEvents)
        .listen(_onBroadcast);
    _typing = realtime.typingEvents.listen(_onTyping);
    if (target.kind == ChatKind.dm) {
      _reads = realtime.dmReads.listen(_onReadReceipt);
    }
    // Anything that arrives while the socket is down is simply lost by the
    // server — it has no backlog to replay — so reconnecting has to pull the
    // history again rather than trust what is on screen.
    _status = realtime.statusChanges.listen((status) {
      if (status == RealtimeStatus.connected && _loadedOnce) {
        unawaited(_catchUp());
      }
    });
    _namespaceConnect = (target.kind == ChatKind.room
            ? realtime.roomConnectEvents
            : realtime.dmConnectEvents)
        .listen((_) {
          if (!mounted) return;
          if (_loadedOnce) {
            unawaited(_catchUp());
          } else {
            unawaited(_join());
          }
        });
    unawaited(_join());
  }

  Future<void> _join() async {
    final ack = target.kind == ChatKind.room
        ? await realtime.joinRoom(target.id)
        : await realtime.joinConversation(target.id);
    if (!mounted) return;
    state = state.copyWith(live: ack['ok'] == true);
    // Opening a conversation is what marks it read; the socket path also
    // tells the peer, the REST fallback just stores it.
    unawaited(_markRead());
  }

  Future<List<Map<String, dynamic>>> _fetch({String? before}) {
    return target.kind == ChatKind.room
        ? repository.roomMessages(target.id, take: _pageSize, before: before)
        : repository.conversationMessages(
            target.id,
            take: _pageSize,
            before: before,
          );
  }

  Future<void> _load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final rows = await _fetch();
      if (!mounted) return;
      state = state.copyWith(
        loading: false,
        messages: rows.map(ChatMessage.fromApi).toList(),
        hasMore: rows.length >= _pageSize,
        clearError: true,
      );
      _loadedOnce = true;
      unawaited(_markRead());
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        loading: false,
        error: describeError(e, fallback: 'Could not load messages'),
      );
      // A failed first load still counts as "we have tried", so a later
      // reconnect retries instead of waiting for a transition that already
      // happened.
      _loadedOnce = true;
    }
  }

  /// Silent re-read after a reconnect: keeps what is on screen, folds in
  /// whatever was missed, and re-asserts `join`/read state.
  Future<void> _catchUp() async {
    if (_catchingUp) return;
    _catchingUp = true;
    try {
      final rows = await _fetch();
      if (!mounted) return;
      _merge(rows.map(ChatMessage.fromApi).toList());
      unawaited(_join());
    } catch (_) {
      // The last known history stays on screen; the next transition retries.
    } finally {
      _catchingUp = false;
    }
  }

  Future<void> silentSync() async {
    if (!mounted || !_loadedOnce || state.loading || state.loadingOlder) return;
    try {
      final rows = await _fetch();
      if (!mounted) return;
      _merge(rows.map(ChatMessage.fromApi).toList());
    } catch (_) {
      // Background sync never surfaces transient errors.
    }
  }

  void _merge(List<ChatMessage> incoming) {
    if (incoming.isEmpty) return;
    final incomingById = {for (final m in incoming) m.id: m};
    var changed = false;
    final updated = <ChatMessage>[];
    for (final existing in state.messages) {
      final fresh = incomingById[existing.id];
      if (fresh != null) {
        final nextImage = existing.imageUrl ?? fresh.imageUrl;
        final nextRead = existing.readAt ?? fresh.readAt;
        if (nextImage != existing.imageUrl || nextRead != existing.readAt) {
          changed = true;
          updated.add(existing.copyWith(imageUrl: nextImage, readAt: nextRead));
        } else {
          updated.add(existing);
        }
      } else {
        updated.add(existing);
      }
    }
    final known = {for (final m in updated) m.id};
    final added = [
      for (final m in incoming)
        if (!known.contains(m.id)) m,
    ];
    if (added.isNotEmpty) changed = true;
    if (!changed) return;

    final merged = [
      ...updated,
      ...added,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    state = state.copyWith(messages: merged);

    if (added.isNotEmpty) {
      unawaited(_checkPeerAdded(added));
    }
  }

  Future<void> _checkPeerAdded(List<ChatMessage> added) async {
    final me = await _me;
    if (!mounted || me == null) return;
    if (added.any((m) => m.senderId != me)) {
      await _markRead();
    }
  }

  Future<void> catchUp() => _catchUp();

  Future<void> reload() => _load();

  /// Pulls the page below the oldest row currently held.
  Future<void> loadOlder() async {
    if (state.loadingOlder || !state.hasMore || state.messages.isEmpty) return;
    state = state.copyWith(loadingOlder: true, clearOlderError: true);
    try {
      final oldest = state.messages.first.createdAt.toIso8601String();
      final rows = await _fetch(before: oldest);
      if (!mounted) return;
      final older = rows.map(ChatMessage.fromApi).toList();
      final known = {for (final m in state.messages) m.id};
      state = state.copyWith(
        loadingOlder: false,
        hasMore: older.length >= _pageSize,
        messages: [
          for (final m in older)
            if (!known.contains(m.id)) m,
          ...state.messages,
        ],
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        loadingOlder: false,
        olderError: describeError(e, fallback: 'Could not load older messages'),
      );
    }
  }

  Future<bool> send(String text, {String? imageUrl}) async {
    final trimmed = text.trim();
    final image = imageUrl?.trim();
    if ((trimmed.isEmpty && (image == null || image.isEmpty)) || state.sending) {
      return false;
    }
    state = state.copyWith(sending: true, clearSendError: true);
    try {
      final ack = target.kind == ChatKind.room
          ? await realtime.sendRoomMessage(
              target.id,
              trimmed,
              imageUrl: image,
            )
          : await realtime.sendConversationMessage(
              target.id,
              trimmed,
              imageUrl: image,
            );
      if (ack['ok'] == true) {
        if (!mounted) return true;
        state = state.copyWith(sending: false);
        _add(ChatMessage.fromApi(ack));
        return true;
      }
      final saved = target.kind == ChatKind.room
          ? await repository.sendRoomMessage(
              target.id,
              trimmed,
              imageUrl: image,
            )
          : await repository.sendConversationMessage(
              target.id,
              trimmed,
              imageUrl: image,
            );
      if (!mounted) return true;
      state = state.copyWith(sending: false);
      _add(ChatMessage.fromApi(saved));
      return true;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        sending: false,
        sendError: describeError(e, fallback: 'Message not sent'),
      );
      return false;
    }
  }

  Future<void> retrySend(String text, {String? imageUrl}) =>
      send(text, imageUrl: imageUrl);

  /// Called by the composer on every edit. Throttled, because a keystroke
  /// notice per key is both pointless and a fast way to get rate-limited.
  void notifyTyping() {
    final socketLive = target.kind == ChatKind.room
        ? (realtime.isLive || realtime.isRoomsLive)
        : (realtime.isLive || realtime.isDmsLive);
    if (!socketLive) return;
    final now = DateTime.now();
    if (_lastTypingSent != null &&
        now.difference(_lastTypingSent!) < const Duration(milliseconds: 1500)) {
      return;
    }
    _lastTypingSent = now;
    if (target.kind == ChatKind.room) {
      realtime.sendRoomTyping(target.id);
    } else {
      realtime.sendConversationTyping(target.id);
    }
  }

  void _onBroadcast(Map<String, dynamic> payload) {
    final key = target.kind == ChatKind.room ? 'roomId' : 'conversationId';
    if (payload[key] != target.id) return;
    final incoming = ChatMessage.fromApi(payload);
    final added = _add(incoming);
    if (added) {
      unawaited(_markIncomingReadIfPeer(incoming.senderId));
    }
  }

  Future<void> _markIncomingReadIfPeer(String senderId) async {
    final me = await _me;
    if (!mounted || me == null || senderId == me) return;
    await _markRead();
  }

  void _onTyping(Map<String, dynamic> payload) {
    final key = target.kind == ChatKind.room ? 'roomId' : 'conversationId';
    if (payload[key] != target.id) return;
    final who = payload['userId'] as String?;
    if (payload['isTyping'] == false || who == null) {
      _peerTypingTimer?.cancel();
      if (mounted) state = state.copyWith(clearTypingUserId: true);
      return;
    }
    state = state.copyWith(typingUserId: who);
    _peerTypingTimer?.cancel();
    _peerTypingTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) state = state.copyWith(clearTypingUserId: true);
    });
  }

  Future<void> _onReadReceipt(Map<String, dynamic> payload) async {
    if (payload['conversationId'] != target.id) return;
    final me = await _me;
    if (!mounted || me == null) return;
    // Our own receipt comes back too; only the peer's changes anything.
    if (payload['byUserId'] == me) return;
    final readAt = DateTime.now().toIso8601String();
    state = state.copyWith(messages: [
      for (final m in state.messages)
        if (m.senderId == me && !m.isRead) m.copyWith(readAt: readAt) else m,
    ]);
  }

  bool _add(ChatMessage message) {
    if (message.id.isEmpty) return false;
    if (state.messages.any((m) => m.id == message.id)) return false;
    state = state.copyWith(messages: [...state.messages, message]);
    return true;
  }

  Future<void> _markRead() async {
    try {
      if (target.kind == ChatKind.dm) {
        if (realtime.isLive || realtime.isDmsLive) {
          await realtime.markConversationRead(target.id);
        } else {
          await repository.markConversationRead(target.id);
        }
      } else {
        await repository.markRoomRead(target.id);
      }
    } catch (_) {
      // Read state is a nicety; a failed receipt must never break the thread.
    }
  }

  @override
  void dispose() {
    _poller?.dispose();
    _messages?.cancel();
    _reads?.cancel();
    _typing?.cancel();
    _status?.cancel();
    _namespaceConnect?.cancel();
    _peerTypingTimer?.cancel();
    if (target.kind == ChatKind.room) {
      unawaited(realtime.leaveRoom(target.id));
    } else {
      unawaited(realtime.leaveConversation(target.id));
    }
    super.dispose();
  }
}

final chatProvider = StateNotifierProvider.autoDispose
    .family<ChatController, ChatState, ChatTarget>((ref, target) {
  return ChatController(
    target: target,
    repository: ref.watch(chatRepositoryProvider),
    realtime: ref.watch(realtimeProvider),
  );
});
