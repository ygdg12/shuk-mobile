import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auto_refresh.dart';
import '../../core/formatting.dart';
import '../../core/push_notifications.dart';
import '../../core/realtime_client.dart';
import '../auth/session.dart';
import 'notifications_repository.dart';

class NotificationsState {
  const NotificationsState({
    this.items = const [],
    this.unreadCount = 0,
    this.nextCursor,
    this.initialized = false,
    this.loading = false,
    this.loadingMore = false,
    this.error,
  });

  final List<Map<String, dynamic>> items;
  final int unreadCount;
  final String? nextCursor;
  final bool initialized;
  final bool loading;
  final bool loadingMore;
  final String? error;

  NotificationsState copyWith({
    List<Map<String, dynamic>>? items,
    int? unreadCount,
    String? nextCursor,
    bool clearNextCursor = false,
    bool? initialized,
    bool? loading,
    bool? loadingMore,
    Object? error = _noError,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      nextCursor: clearNextCursor ? null : (nextCursor ?? this.nextCursor),
      initialized: initialized ?? this.initialized,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      error: identical(error, _noError) ? this.error : error as String?,
    );
  }

  static const Object _noError = Object();
}

class NotificationsController extends StateNotifier<NotificationsState> {
  NotificationsController(
    this._repo,
    Stream<Map<String, dynamic>> events,
    bool signedIn, {
    Stream<int>? unreadCounts,
    this.onClearedNotification,
    this.onClearedAll,
  }) : super(const NotificationsState()) {
    _events = events.listen(_onLive);
    _unreadSub = unreadCounts?.listen(_onUnreadCount);
    _signedIn = signedIn;
    _poller = SilentPoller(
      onRefresh: silentRefresh,
      shouldPoll: () => _signedIn && !state.loading && !state.loadingMore,
    );
    if (signedIn) {
      _poller!.start();
      unawaited(refresh());
    }
  }

  final NotificationsRepository _repo;
  final Future<void> Function(String id)? onClearedNotification;
  final Future<void> Function()? onClearedAll;
  StreamSubscription<Map<String, dynamic>>? _events;
  StreamSubscription<int>? _unreadSub;
  SilentPoller? _poller;
  int _generation = 0;
  bool _signedIn = false;
  bool _loadedMore = false;

  Future<void> refresh() {
    _signedIn = true;
    _loadedMore = false;
    _poller?.start();
    return _load(reset: true);
  }

  Future<void> silentRefresh() async {
    if (!_signedIn || state.loading || state.loadingMore) return;
    final generation = _generation;
    try {
      final page = await _repo.list();
      var rows = asMapList(page['data']);
      if (generation != _generation || !_signedIn) return;
      final count = await _unreadCount(rows);
      if (generation != _generation || !_signedIn) return;
      final loadedUnread = rows.where((r) => r['readAt'] == null).length;
      if (count > loadedUnread && page['nextCursor'] != null) {
        try {
          final unreadPage = await _repo.list(unreadOnly: true);
          if (generation != _generation || !_signedIn) return;
          final extraUnread = asMapList(unreadPage['data']);
          final seenIds = {
            for (final r in rows)
              if (r['id'] != null) r['id'],
          };
          rows = [
            ...rows,
            for (final u in extraUnread)
              if (u['id'] != null && !seenIds.contains(u['id'])) u,
          ];
        } catch (_) {}
      }
      final merged = mergeNewestPage(
        state.items,
        rows,
        preserveTail: _loadedMore,
      );
      final nextCursor =
          _loadedMore ? state.nextCursor : page['nextCursor'] as String?;
      if (jsonDataEquals(state.items, merged) &&
          state.unreadCount == count &&
          state.nextCursor == nextCursor &&
          state.initialized) {
        return;
      }
      state = state.copyWith(
        items: merged,
        unreadCount: count,
        nextCursor: nextCursor,
        initialized: true,
        error: null,
      );
    } catch (_) {
      // Silent background sync must never interrupt or show an error banner.
    }
  }

  Future<void> loadMore() {
    final cursor = state.nextCursor;
    if (cursor == null || state.loadingMore) return Future<void>.value();
    _loadedMore = true;
    return _load(reset: false, cursor: cursor);
  }

  Future<void> markRead(String id) async {
    final index = state.items.indexWhere((item) => item['id'] == id);
    final previous = state.items;
    final previousCount = state.unreadCount;

    if (index >= 0) {
      final wasUnread = previous[index]['readAt'] == null;
      final updated = List<Map<String, dynamic>>.from(previous);
      updated[index] = <String, dynamic>{
        ...previous[index],
        'readAt': DateTime.now().toUtc().toIso8601String(),
      };
      state = state.copyWith(
        items: updated,
        unreadCount: wasUnread && state.unreadCount > 0
            ? state.unreadCount - 1
            : state.unreadCount,
      );
    } else if (state.unreadCount > 0) {
      state = state.copyWith(unreadCount: state.unreadCount - 1);
    }

    try {
      await _repo.markRead(id);
      if (onClearedNotification != null) {
        unawaited(onClearedNotification!(id));
      }
    } catch (_) {
      state = state.copyWith(items: previous, unreadCount: previousCount);
    }
  }

  /// Marks any loaded unread notifications belonging to a conversation, room,
  /// room request, or post as read locally when the user opens or resolves that
  /// item directly (e.g. from Inbox / DMs / Post screen), and notifies server.
  Future<void> markContextRead({
    String? conversationId,
    String? roomId,
    String? requestId,
    String? postId,
  }) async {
    final matchingIds = <String>[];
    for (final item in state.items) {
      if (item['readAt'] != null) continue;
      final id = item['id'] as String?;
      if (id == null) continue;
      final payload = asMap(item['payload']) ?? const {};
      final matches =
          (conversationId != null &&
              payload['conversationId'] == conversationId) ||
          (requestId != null && payload['requestId'] == requestId) ||
          (roomId != null && payload['roomId'] == roomId) ||
          (postId != null && payload['postId'] == postId);
      if (matches) matchingIds.add(id);
    }
    for (final id in matchingIds) {
      await markRead(id);
    }
  }

  Future<void> markAllRead() async {
    final previous = state.items;
    final previousCount = state.unreadCount;
    final now = DateTime.now().toUtc().toIso8601String();
    state = state.copyWith(
      items: previous
          .map<Map<String, dynamic>>(
            (item) => item['readAt'] == null
                ? <String, dynamic>{...item, 'readAt': now}
                : Map<String, dynamic>.from(item),
          )
          .toList(),
      unreadCount: 0,
    );

    try {
      await _repo.markAllRead();
      if (onClearedAll != null) {
        unawaited(onClearedAll!());
      }
    } catch (_) {
      state = state.copyWith(items: previous, unreadCount: previousCount);
    }
  }

  void reset() {
    _signedIn = false;
    _loadedMore = false;
    _poller?.stop();
    _generation++;
    state = const NotificationsState(initialized: false, loading: false);
    if (onClearedAll != null) {
      unawaited(onClearedAll!());
    }
  }

  @override
  void dispose() {
    _poller?.dispose();
    unawaited(_events?.cancel() ?? Future<void>.value());
    unawaited(_unreadSub?.cancel() ?? Future<void>.value());
    super.dispose();
  }

  Future<void> _load({required bool reset, String? cursor}) async {
    if (!reset && state.loadingMore) return;
    final generation = ++_generation;
    state = state.copyWith(
      clearNextCursor: reset,
      loading: reset ? true : state.loading,
      loadingMore: reset ? state.loadingMore : true,
      error: null,
    );

    try {
      final page = await _repo.list(cursor: cursor);
      var rows = asMapList(page['data']);
      if (generation != _generation) return;
      final count = await _unreadCount(rows);
      if (generation != _generation) return;

      // If older unread notifications sit beyond the newest 20-item page,
      // fetch unread items directly so the badge count never disagrees with
      // the visible "New" section or leaves users hunting for old unread rows.
      if (reset) {
        final loadedUnread = rows.where((r) => r['readAt'] == null).length;
        if (count > loadedUnread && page['nextCursor'] != null) {
          try {
            final unreadPage = await _repo.list(unreadOnly: true);
            if (generation != _generation) return;
            final extraUnread = asMapList(unreadPage['data']);
            final seenIds = {
              for (final r in rows)
                if (r['id'] != null) r['id'],
            };
            rows = [
              ...rows,
              for (final u in extraUnread)
                if (u['id'] != null && !seenIds.contains(u['id'])) u,
            ];
          } catch (_) {
            // Optional optimisation; older servers simply ignore unreadOnly.
          }
        }
      }

      state = state.copyWith(
        items: reset ? rows : [...state.items, ...rows],
        unreadCount: count,
        nextCursor: page['nextCursor'] as String?,
        initialized: true,
        loading: false,
        loadingMore: false,
      );
    } catch (e) {
      if (generation != _generation) return;
      state = state.copyWith(
        initialized: true,
        loading: false,
        loadingMore: false,
        error: 'Could not load notifications',
      );
    }
  }

  Future<int> _unreadCount(List<Map<String, dynamic>> rows) async {
    try {
      return await _repo.unreadCount();
    } catch (_) {
      return rows.where((row) => row['readAt'] == null).length;
    }
  }

  void _onUnreadCount(int count) {
    if (count < 0) return;
    if (state.unreadCount != count) {
      state = state.copyWith(unreadCount: count);
    }
  }

  void _onLive(Map<String, dynamic> notification) {
    final id = notification['id'] as String?;
    if (id != null && state.items.any((item) => item['id'] == id)) return;
    final updated = [notification, ...state.items];
    if (updated.length > 20) updated.removeLast();
    state = state.copyWith(
      items: updated,
      unreadCount: notification['readAt'] == null
          ? state.unreadCount + 1
          : state.unreadCount,
      initialized: true,
      error: null,
    );
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsController, NotificationsState>((ref) {
      final repo = ref.watch(notificationsRepositoryProvider);
      final realtime = ref.watch(realtimeProvider);
      final push = ref.read(pushNotificationsProvider);
      final controller = NotificationsController(
        repo,
        realtime.notificationEvents,
        ref.read(sessionProvider).isRegistered,
        unreadCounts: realtime.unreadCountEvents,
        onClearedNotification: push.clearLocalNotification,
        onClearedAll: push.clearAllLocalNotifications,
      );
      ref.listen<SessionState>(sessionProvider, (previous, next) {
        if (!next.isRegistered && previous?.isRegistered == true) {
          controller.reset();
        } else if (next.isRegistered && previous?.isRegistered != true) {
          unawaited(controller.refresh());
        }
      });
      return controller;
    });
