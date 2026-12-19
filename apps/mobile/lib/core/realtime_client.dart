import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/env.dart';
import '../features/auth/session.dart';
import 'formatting.dart';
import 'token_store.dart';

enum RealtimeStatus { idle, connecting, connected }

/// The app's Socket.IO connections.
///
/// The API exposes `/rooms`, `/dms` and `/notifications`, each on its own
/// socket because the gateway authenticates the handshake rather than
/// individual events. Three things make this more than `io()` and forget:
///
///  * **Re-joining.** The server only broadcasts a Socket.IO room to sockets
///    that called `join`, so a connection that drops has to re-join everything
///    it had joined — otherwise chat goes quiet while looking connected.
///  * **Token freshness.** The gateway drops a connection whose JWT fails to
///    verify, and socket.io never retries a *server-initiated* disconnect. A
///    rejection therefore has to trigger a token refresh and a rebuild.
///  * **Acks.** Every client event is answered with `{ ok: ... }`, so callers
///    need a future they can branch on rather than a fire-and-forget emit.
///
/// Screens treat a failed ack as "the socket is not usable right now" and fall
/// back to the REST endpoints, which carry identical semantics.
class RealtimeClient {
  final _roomEvents = StreamController<Map<String, dynamic>>.broadcast();
  final _dmEvents = StreamController<Map<String, dynamic>>.broadcast();
  final _roomConnectEvents = StreamController<void>.broadcast();
  final _dmConnectEvents = StreamController<void>.broadcast();
  final _dmReads = StreamController<Map<String, dynamic>>.broadcast();
  final _typingEvents = StreamController<Map<String, dynamic>>.broadcast();
  final _roomRequestEvents = StreamController<Map<String, dynamic>>.broadcast();
  final _notificationEvents =
      StreamController<Map<String, dynamic>>.broadcast();
  final _unreadCountEvents = StreamController<int>.broadcast();
  final _statusEvents = StreamController<RealtimeStatus>.broadcast();

  io.Socket? _rooms;
  io.Socket? _dms;
  io.Socket? _notifications;

  final Set<String> _joinedRooms = <String>{};
  final Set<String> _joinedConversations = <String>{};

  bool _wanted = false;
  RealtimeStatus _status = RealtimeStatus.idle;
  int _recoveries = 0;
  DateTime? _lastRecovery;
  DateTime? _lastRefresh;

  RealtimeStatus get status => _status;

  bool get isLive => _status == RealtimeStatus.connected;

  bool get isRoomsLive => _rooms?.connected ?? false;

  bool get isDmsLive => _dms?.connected ?? false;

  /// Fires whenever the `/rooms` namespace finishes (re)connecting.
  Stream<void> get roomConnectEvents => _roomConnectEvents.stream;

  /// Fires whenever the `/dms` namespace finishes (re)connecting.
  Stream<void> get dmConnectEvents => _dmConnectEvents.stream;

  /// Anything the room namespace broadcast, keyed by `roomId`.
  Stream<Map<String, dynamic>> get roomEvents => _roomEvents.stream;

  /// Anything the DM namespace broadcast, keyed by `conversationId`.
  Stream<Map<String, dynamic>> get dmEvents => _dmEvents.stream;

  /// Read receipts from the peer, `{ conversationId, byUserId }`.
  Stream<Map<String, dynamic>> get dmReads => _dmReads.stream;

  /// Keystroke notices, `{ roomId | conversationId, userId, isTyping }`.
  ///
  /// Emitted by the *other* side only: the server fans these out with `to()`,
  /// which excludes the sender.
  Stream<Map<String, dynamic>> get typingEvents => _typingEvents.stream;

  /// Room-request traffic, `{ event: created | accepted | declined, ... }`.
  ///
  /// Requests reach a member who is in no thread at all, which is why this
  /// rides the rooms namespace rather than any per-thread broadcast.
  Stream<Map<String, dynamic>> get roomRequestEvents =>
      _roomRequestEvents.stream;

  Stream<Map<String, dynamic>> get notificationEvents =>
      _notificationEvents.stream;

  Stream<int> get unreadCountEvents => _unreadCountEvents.stream;

  Stream<RealtimeStatus> get statusChanges => _statusEvents.stream;

  /// Opens both namespaces. Safe to call repeatedly; only the first call
  /// while the session wants a connection does anything.
  void connect() {
    if (_wanted) return;
    _wanted = true;
    _recoveries = 0;
    _open();
  }

  void disconnect() {
    if (!_wanted && _rooms == null && _dms == null && _notifications == null) {
      return;
    }
    _wanted = false;
    _recoveries = 0;
    _teardown();
    _setStatus(RealtimeStatus.idle);
  }

  Future<Map<String, dynamic>> joinRoom(String roomId) async {
    _joinedRooms.add(roomId);
    final ack = await _ack(_rooms, 'join', {'roomId': roomId});
    if (ack['error'] == 'forbidden') _joinedRooms.remove(roomId);
    return ack;
  }

  Future<void> leaveRoom(String roomId) async {
    _joinedRooms.remove(roomId);
    await _ack(_rooms, 'leave', {'roomId': roomId});
  }

  Future<Map<String, dynamic>> sendRoomMessage(
    String roomId,
    String text, {
    String? imageUrl,
  }) {
    return _ack(_rooms, 'message', {
      'roomId': roomId,
      'text': text,
      'imageUrl': ?imageUrl,
    });
  }

  Future<Map<String, dynamic>> joinConversation(String conversationId) async {
    _joinedConversations.add(conversationId);
    final ack = await _ack(_dms, 'join', {'conversationId': conversationId});
    if (ack['error'] == 'forbidden') _joinedConversations.remove(conversationId);
    return ack;
  }

  Future<void> leaveConversation(String conversationId) async {
    _joinedConversations.remove(conversationId);
    await _ack(_dms, 'leave', {'conversationId': conversationId});
  }

  Future<Map<String, dynamic>> sendConversationMessage(
    String conversationId,
    String text, {
    String? imageUrl,
  }) {
    return _ack(_dms, 'message', {
      'conversationId': conversationId,
      'text': text,
      'imageUrl': ?imageUrl,
    });
  }

  Future<Map<String, dynamic>> markConversationRead(String conversationId) {
    return _ack(_dms, 'read', {'conversationId': conversationId});
  }

  /// Fire-and-forget: typing is far too chatty to queue behind a 10s ack
  /// timeout, and a dropped notice costs nothing.
  void sendRoomTyping(String roomId, {bool isTyping = true}) {
    _rooms?.emit('typing', {'roomId': roomId, 'isTyping': isTyping});
  }

  void sendConversationTyping(String conversationId, {bool isTyping = true}) {
    _dms?.emit('typing', {
      'conversationId': conversationId,
      'isTyping': isTyping,
    });
  }

  void dispose() {
    disconnect();
    _roomEvents.close();
    _dmEvents.close();
    _roomConnectEvents.close();
    _dmConnectEvents.close();
    _dmReads.close();
    _typingEvents.close();
    _roomRequestEvents.close();
    _notificationEvents.close();
    _unreadCountEvents.close();
    _statusEvents.close();
  }

  // -------------------------------------------------------------------------

  void _open() {
    _teardown();
    _rooms = _openNamespace(
      '/rooms',
      _joinedRooms,
      onMessage: _roomEvents.add,
      onTyping: _typingEvents.add,
      onRoomRequest: _roomRequestEvents.add,
    );
    _dms = _openNamespace(
      '/dms',
      _joinedConversations,
      onMessage: _dmEvents.add,
      onRead: _dmReads.add,
      onTyping: _typingEvents.add,
    );
    _notifications = _openNamespace(
      '/notifications',
      const <String>{},
      onMessage: (_) {},
      onNotification: _notificationEvents.add,
      onUnreadCount: _unreadCountEvents.add,
    );
    _setStatus(RealtimeStatus.connecting);
  }

  void _teardown() {
    final oldRooms = _rooms;
    final oldDms = _dms;
    final oldNotifications = _notifications;
    // Null out first: `dispose()` synchronously fires `disconnect`, and those
    // handlers must recognise the socket as stale instead of acting on a
    // connection this class has already given up on.
    _rooms = null;
    _dms = null;
    _notifications = null;
    oldRooms?.dispose();
    oldDms?.dispose();
    oldNotifications?.dispose();
  }

  io.Socket _openNamespace(
    String path,
    Set<String> joined, {
    required void Function(Map<String, dynamic>) onMessage,
    void Function(Map<String, dynamic>)? onRead,
    void Function(Map<String, dynamic>)? onTyping,
    void Function(Map<String, dynamic>)? onRoomRequest,
    void Function(Map<String, dynamic>)? onNotification,
    void Function(int)? onUnreadCount,
  }) {
    final key = path == '/rooms' ? 'roomId' : 'conversationId';
    final socket = io.io(
      '${Env.apiBaseUrl}$path',
      io.OptionBuilder()
          .setTransports(['websocket'])
          // Re-read on every (re)connect packet: the token a first attempt
          // used may well be expired by the time the manager retries.
          .setAuthFn((done) async {
            String? token;
            try {
              token = await TokenStore.freshAccess();
            } catch (_) {
              token = null;
            }
            done(token == null ? <String, dynamic>{} : {'token': token});
          })
          .enableReconnection()
          .build(),
    );

    bool isCurrent() => identical(
      path == '/rooms'
          ? _rooms
          : path == '/dms'
          ? _dms
          : _notifications,
      socket,
    );

    socket.onConnect((_) {
      if (!isCurrent() || !_wanted) return;
      _recoveries = 0;
      // Re-establish the Socket.IO rooms this namespace had joined before the
      // drop. Without this the socket is healthy and receives nothing.
      for (final id in joined.toList()) {
        socket.emitWithAck('join', {key: id});
      }
      _updateStatus();
      if (path == '/rooms') {
        _roomConnectEvents.add(null);
      } else if (path == '/dms') {
        _dmConnectEvents.add(null);
      }
    });

    socket.onConnectError((_) {
      if (!isCurrent() || !_wanted) return;
      unawaited(_throttledRefresh());
      _updateStatus();
    });

    socket.onDisconnect((reason) {
      if (!isCurrent() || !_wanted) return;
      if (reason == 'io server disconnect') {
        // The gateway only disconnects on a failed JWT, and socket.io will
        // not retry a server disconnect — so recovery is on us.
        unawaited(_recover());
      }
      _updateStatus();
    });

    socket.on('message', (data) {
      if (!isCurrent()) return;
      final map = asMap(data);
      if (map != null) onMessage(map);
    });

    if (onRead != null) {
      socket.on('read', (data) {
        if (!isCurrent()) return;
        final map = asMap(data);
        if (map != null) onRead(map);
      });
    }

    if (onTyping != null) {
      socket.on('typing', (data) {
        if (!isCurrent()) return;
        final map = asMap(data);
        if (map != null) onTyping(map);
      });
    }

    if (onRoomRequest != null) {
      socket.on('room_request', (data) {
        if (!isCurrent()) return;
        final map = asMap(data);
        if (map != null) onRoomRequest(map);
      });
    }

    if (onNotification != null) {
      socket.on('notification', (data) {
        if (!isCurrent()) return;
        final map = asMap(data);
        if (map != null) onNotification(map);
      });
    }

    if (onUnreadCount != null) {
      socket.on('unread_count', (data) {
        if (!isCurrent()) return;
        final map = asMap(data);
        final count = map?['count'];
        if (count is int) onUnreadCount(count);
      });
    }

    return socket;
  }

  Future<void> _recover() async {
    final now = DateTime.now();
    if (_lastRecovery != null &&
        now.difference(_lastRecovery!) < const Duration(seconds: 5)) {
      return;
    }
    if (_recoveries >= 5) {
      // A session that keeps getting rejected is not going to start working;
      // stop burning battery and let the UI show chat as offline.
      disconnect();
      return;
    }
    _lastRecovery = now;
    _recoveries++;
    await _throttledRefresh();
    if (!_wanted) return;
    _open();
  }

  Future<void> _throttledRefresh() async {
    final now = DateTime.now();
    if (_lastRefresh != null &&
        now.difference(_lastRefresh!) < const Duration(seconds: 5)) {
      return;
    }
    _lastRefresh = now;
    await TokenStore.refresh();
  }

  Future<Map<String, dynamic>> _ack(
    io.Socket? socket,
    String event,
    Map<String, dynamic> payload,
  ) async {
    if (socket == null || !socket.connected) {
      return {'ok': false, 'error': 'offline'};
    }
    try {
      final raw = await socket
          .emitWithAckAsync(event, payload)
          .timeout(const Duration(seconds: 10));
      return asMap(raw) ?? const {'ok': false, 'error': 'bad-ack'};
    } on TimeoutException {
      return {'ok': false, 'error': 'timeout'};
    } catch (_) {
      return {'ok': false, 'error': 'failed'};
    }
  }

  void _updateStatus() {
    if (!_wanted) {
      _setStatus(RealtimeStatus.idle);
      return;
    }
    if ((_rooms?.connected ?? false) &&
        (_dms?.connected ?? false) &&
        (_notifications?.connected ?? false)) {
      _setStatus(RealtimeStatus.connected);
    } else if (_rooms != null || _dms != null || _notifications != null) {
      _setStatus(RealtimeStatus.connecting);
    } else {
      _setStatus(RealtimeStatus.idle);
    }
  }

  void _setStatus(RealtimeStatus next) {
    if (_status == next) return;
    _status = next;
    _statusEvents.add(next);
  }
}

/// Lives for the whole app. The session decides when there is anything worth
/// connecting for, so chat sockets open on sign-in and close on sign-out.
final realtimeProvider = Provider<RealtimeClient>((ref) {
  final client = RealtimeClient();
  if (ref.read(sessionProvider).isRegistered) client.connect();
  ref.listen<SessionState>(sessionProvider, (_, next) {
    if (next.isRegistered) {
      client.connect();
    } else {
      client.disconnect();
    }
  });
  ref.onDispose(client.dispose);
  return client;
});
