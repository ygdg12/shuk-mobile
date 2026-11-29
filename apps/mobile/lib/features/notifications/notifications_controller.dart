import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting.dart';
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
    bool signedIn,
  ) : super(const NotificationsState()) {
    _events = events.listen(_onLive);
    if (signedIn) unawaited(refresh());
  }

  final NotificationsRepository _repo;
  StreamSubscription<Map<String, dynamic>>? _events;
  int _generation = 0;

  Future<void> refresh() => _load(reset: true);

  Future<void> loadMore() {
    final cursor = state.nextCursor;
    if (cursor == null || state.loadingMore) return Future<void>.value();
    return _load(reset: false, cursor: cursor);
  }

  Future<void> markRead(String id) async {
    final index = state.items.indexWhere((item) => item['id'] == id);
    if (index < 0) {
      try {
        await _repo.markRead(id);
      } catch (_) {}
      return;
    }

    final previous = state.items;
    final previousCount = state.unreadCount;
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

    try {
      await _repo.markRead(id);
    } catch (e) {
      state = state.copyWith(items: previous, unreadCount: previousCount);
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
    } catch (_) {
      state = state.copyWith(items: previous, unreadCount: previousCount);
    }
  }

  void reset() {
    _generation++;
    state = const NotificationsState();
  }

  @override
  void dispose() {
    unawaited(_events?.cancel() ?? Future<void>.value());
    super.dispose();
  }

  Future<void> _load({required bool reset, String? cursor}) async {
    if (reset ? state.loading : state.loadingMore) return;
    final generation = ++_generation;
    state = state.copyWith(
      clearNextCursor: reset,
      loading: reset ? true : state.loading,
      loadingMore: reset ? state.loadingMore : true,
      error: null,
    );

    try {
      final page = await _repo.list(cursor: cursor);
      final rows = asMapList(page['data']);
      if (generation != _generation) return;
      final count = await _unreadCount(rows);
      if (generation != _generation) return;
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
      final events = ref.watch(realtimeProvider).notificationEvents;
      final controller = NotificationsController(
        repo,
        events,
        ref.read(sessionProvider).isRegistered,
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
