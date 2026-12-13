import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shuk_mobile/core/realtime_client.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/session.dart';
import 'package:shuk_mobile/features/notifications/notification_routes.dart';
import 'package:shuk_mobile/features/notifications/notifications_controller.dart';
import 'package:shuk_mobile/features/notifications/notifications_repository.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio());

  @override
  Future<SessionState> restoreSession() async => const SessionState.visitor();
}

class _FakeNotificationsRepository extends NotificationsRepository {
  _FakeNotificationsRepository() : super(Dio());

  final marked = <String>[];
  int markAllCalls = 0;

  @override
  Future<Map<String, dynamic>> list({String? cursor}) async => {
        'data': [
          {
            'id': 'n1',
            'type': 'dm_message',
            'payload': {'conversationId': 'c1'},
            'readAt': null,
            'createdAt': '2026-11-29T10:00:00Z',
          },
          {
            'id': 'n2',
            'type': 'post_comment',
            'payload': {'postId': 'p1'},
            'readAt': null,
            'createdAt': '2026-11-29T09:00:00Z',
          },
        ],
        'nextCursor': null,
      };

  @override
  Future<int> unreadCount() async => 2;

  @override
  Future<void> markRead(String id) async {
    marked.add(id);
  }

  @override
  Future<void> markAllRead() async {
    markAllCalls++;
  }
}

class _FakeRealtimeClient extends RealtimeClient {
  final _events = StreamController<Map<String, dynamic>>.broadcast();

  @override
  Stream<Map<String, dynamic>> get notificationEvents => _events.stream;

  void emit(Map<String, dynamic> notification) => _events.add(notification);

  @override
  void dispose() {
    _events.close();
    super.dispose();
  }
}

void main() {
  late ProviderContainer container;
  late _FakeNotificationsRepository repo;
  late _FakeRealtimeClient realtime;

  setUp(() {
    repo = _FakeNotificationsRepository();
    realtime = _FakeRealtimeClient();
    container = ProviderContainer(
      overrides: [
        notificationsRepositoryProvider.overrideWithValue(repo),
        realtimeProvider.overrideWithValue(realtime),
        sessionProvider.overrideWith(
          (ref) => SessionController(_FakeAuthRepository()),
        ),
      ],
    );
  });

  tearDown(() => container.dispose());

  test('loads notifications and reports the server unread count', () async {
    await container.read(notificationsProvider.notifier).refresh();
    final state = container.read(notificationsProvider);

    expect(state.items.length, 2);
    expect(state.unreadCount, 2);
    expect(state.error, isNull);
  });

  test('marks a notification read optimistically', () async {
    await container.read(notificationsProvider.notifier).refresh();
    await container.read(notificationsProvider.notifier).markRead('n1');

    expect(repo.marked, ['n1']);
    expect(container.read(notificationsProvider).unreadCount, 1);
    expect(
      container.read(notificationsProvider).items.first['readAt'],
      isNotNull,
    );
  });

  test('adds live notifications and can mark everything read', () async {
    await container.read(notificationsProvider.notifier).refresh();
    realtime.emit({
      'id': 'n3',
      'type': 'room_invite',
      'payload': {'roomId': 'r1'},
      'readAt': null,
      'createdAt': '2026-11-29T11:00:00Z',
    });
    await Future<void>.delayed(Duration.zero);

    expect(container.read(notificationsProvider).items.first['id'], 'n3');
    expect(container.read(notificationsProvider).unreadCount, 3);

    await container.read(notificationsProvider.notifier).markAllRead();
    expect(repo.markAllCalls, 1);
    expect(container.read(notificationsProvider).unreadCount, 0);
  });

  test('routes room request notifications to inbox rooms tab', () {
    expect(
      routeForNotification('room_invite', {
        'requestId': 'req1',
        'roomName': 'Night owls',
        'isRoomRequest': true,
      }),
      '/inbox?tab=rooms',
    );
    expect(
      routeForNotification('room_invite', {'roomId': 'room1'}),
      '/chats/room/room1',
    );
  });
}
