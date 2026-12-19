import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shuk_mobile/core/realtime_client.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/session.dart';
import 'package:shuk_mobile/features/notifications/notification_routes.dart';
import 'package:shuk_mobile/features/notifications/notifications_controller.dart';
import 'package:shuk_mobile/features/notifications/notifications_repository.dart';
import 'package:shuk_mobile/features/notifications/screens/notifications_screen.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio());

  @override
  Future<SessionState> restoreSession() async => const SessionState.visitor();
}

class _FakeNotificationsRepository extends NotificationsRepository {
  _FakeNotificationsRepository() : super(Dio());

  final marked = <String>[];
  int markAllCalls = 0;
  int serverUnreadCount = 2;
  String? nextCursorValue;
  List<Map<String, dynamic>> pageItems = [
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
  ];
  List<Map<String, dynamic>> extraUnreadItems = const [];

  @override
  Future<Map<String, dynamic>> list({
    String? cursor,
    bool unreadOnly = false,
  }) async {
    if (unreadOnly) {
      return {'data': extraUnreadItems, 'nextCursor': null};
    }
    return {'data': pageItems, 'nextCursor': nextCursorValue};
  }

  @override
  Future<int> unreadCount() async => serverUnreadCount;

  @override
  Future<void> markRead(String id) async {
    marked.add(id);
  }

  @override
  Future<void> markAllRead() async {
    markAllCalls++;
    serverUnreadCount = 0;
  }
}

class _FakeRealtimeClient extends RealtimeClient {
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  final _unreadCounts = StreamController<int>.broadcast();

  @override
  Stream<Map<String, dynamic>> get notificationEvents => _events.stream;

  @override
  Stream<int> get unreadCountEvents => _unreadCounts.stream;

  void emit(Map<String, dynamic> notification) => _events.add(notification);

  void emitUnread(int count) => _unreadCounts.add(count);

  @override
  void dispose() {
    _events.close();
    _unreadCounts.close();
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

  test('routes room request notifications to inbox rooms tab and accepted requests to room', () {
    expect(
      routeForNotification('room_invite', {
        'requestId': 'req1',
        'roomName': 'Night owls',
        'isRoomRequest': true,
      }),
      '/inbox?tab=rooms',
    );
    expect(
      routeForNotification('room_invite', {
        'requestId': 'req1',
        'roomId': 'room-9',
        'roomRequestAccepted': true,
      }),
      '/chats/room/room-9',
    );
    expect(
      routeForNotification('room_invite', {'roomId': 'room1'}),
      '/chats/room/room1',
    );
  });

  test('decrements unread count even when marked notification is not in page 1', () async {
    repo.serverUnreadCount = 3;
    await container.read(notificationsProvider.notifier).refresh();
    expect(container.read(notificationsProvider).unreadCount, 3);

    await container.read(notificationsProvider.notifier).markRead('older-n9');
    expect(repo.marked, ['older-n9']);
    expect(container.read(notificationsProvider).unreadCount, 2);
  });

  test('clears matching unread notifications when context is read', () async {
    repo.serverUnreadCount = 3;
    repo.pageItems = [
      {
        'id': 'n-dm',
        'type': 'dm_message',
        'payload': {'conversationId': 'conv-42'},
        'readAt': null,
        'createdAt': '2026-11-29T10:00:00Z',
      },
      {
        'id': 'n-req',
        'type': 'room_invite',
        'payload': {'requestId': 'req-7', 'isRoomRequest': true},
        'readAt': null,
        'createdAt': '2026-11-29T09:30:00Z',
      },
      {
        'id': 'n-post',
        'type': 'post_comment',
        'payload': {'postId': 'post-5'},
        'readAt': null,
        'createdAt': '2026-11-29T09:00:00Z',
      },
    ];

    await container.read(notificationsProvider.notifier).refresh();
    expect(container.read(notificationsProvider).unreadCount, 3);

    await container
        .read(notificationsProvider.notifier)
        .markContextRead(conversationId: 'conv-42');
    await container
        .read(notificationsProvider.notifier)
        .markContextRead(requestId: 'req-7');
    await container
        .read(notificationsProvider.notifier)
        .markContextRead(postId: 'post-5');

    expect(repo.marked, ['n-dm', 'n-req', 'n-post']);
    expect(container.read(notificationsProvider).unreadCount, 0);
  });

  test('merges older unread notifications when page 1 shows fewer than unreadCount', () async {
    repo.serverUnreadCount = 3;
    repo.nextCursorValue = 'cursor-1';
    repo.pageItems = [
      {
        'id': 'n-read',
        'type': 'post_comment',
        'payload': {'postId': 'p1'},
        'readAt': '2026-11-29T09:00:00Z',
        'createdAt': '2026-11-29T10:00:00Z',
      },
    ];
    repo.extraUnreadItems = [
      {
        'id': 'old-u1',
        'type': 'report_outcome',
        'payload': {'reason': 'Handled'},
        'readAt': null,
        'createdAt': '2026-11-20T10:00:00Z',
      },
      {
        'id': 'old-u2',
        'type': 'dm_message',
        'payload': {'conversationId': 'c2'},
        'readAt': null,
        'createdAt': '2026-11-19T10:00:00Z',
      },
      {
        'id': 'old-u3',
        'type': 'room_invite',
        'payload': {'roomId': 'r3'},
        'readAt': null,
        'createdAt': '2026-11-18T10:00:00Z',
      },
    ];

    await container.read(notificationsProvider.notifier).refresh();
    final state = container.read(notificationsProvider);
    expect(state.items.map((e) => e['id']).toList(), [
      'n-read',
      'old-u1',
      'old-u2',
      'old-u3',
    ]);
    expect(state.unreadCount, 3);
  });

  testWidgets('tapping an unread non-routable notification marks it read and shows details', (
    tester,
  ) async {
    repo.serverUnreadCount = 1;
    repo.pageItems = [
      {
        'id': 'n-report',
        'type': 'report_outcome',
        'payload': {'reason': 'Reviewed and removed.'},
        'readAt': null,
        'createdAt': '2026-11-29T10:00:00Z',
      },
    ];
    await container.read(notificationsProvider.notifier).refresh();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('A report was resolved'), findsOneWidget);
    expect(find.text('1 new'), findsOneWidget);

    await tester.tap(find.text('A report was resolved'));
    await tester.pumpAndSettle();

    expect(repo.marked, ['n-report']);
    expect(container.read(notificationsProvider).unreadCount, 0);
    expect(find.text('Reviewed and removed.'), findsAtLeastNWidgets(1));
    expect(find.text('Got it'), findsOneWidget);

    container.dispose();
  });
}
