import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shuk_mobile/features/chat/chat_repository.dart';
import 'package:shuk_mobile/features/chat/screens/inbox_screen.dart';

class _FakeChatRepository extends ChatRepository {
  _FakeChatRepository() : super(Dio());

  String? accepted;
  String? declined;

  @override
  Future<Map<String, dynamic>> listRoomRequests() async => {
        'incoming': [
          {
            'id': 'req1',
            'name': 'Late night chats',
            'description': 'A quiet place to talk.',
            'requester': {
              'id': 'u1',
              'username': 'alice',
              'avatarUrl': null,
            },
          },
        ],
        'outgoing': [
          {
            'id': 'req2',
            'name': 'Book club',
            'invitee': {'id': 'u2', 'username': 'bob'},
          },
        ],
      };

  @override
  Future<Map<String, dynamic>> acceptRoomRequest(String requestId) async {
    accepted = requestId;
    return {'roomId': 'room1', 'name': 'Late night chats'};
  }

  @override
  Future<void> declineRoomRequest(String requestId) async {
    declined = requestId;
  }
}

Future<void> _pumpInbox(WidgetTester tester, _FakeChatRepository chat) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/inbox',
    routes: [
      GoRoute(path: '/inbox', builder: (_, _) => const InboxScreen()),
      GoRoute(
        path: '/chats/room/:id',
        builder: (_, _) => const Scaffold(body: Text('room-open')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [chatRepositoryProvider.overrideWithValue(chat)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('inbox lists pending room requests with accept and decline', (
    tester,
  ) async {
    final chat = _FakeChatRepository();
    await _pumpInbox(tester, chat);

    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('u/alice'), findsOneWidget);
    expect(find.textContaining('Late night chats'), findsWidgets);
    expect(find.text('Waiting on u/bob to accept'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Accept'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Decline'), findsOneWidget);
  });

  testWidgets('accepting a request opens the room it creates', (tester) async {
    final chat = _FakeChatRepository();
    await _pumpInbox(tester, chat);

    await tester.tap(find.widgetWithText(FilledButton, 'Accept'));
    await tester.pumpAndSettle();

    expect(chat.accepted, 'req1');
    expect(find.text('room-open'), findsOneWidget);
  });

  testWidgets('declining asks for confirmation before calling the API', (
    tester,
  ) async {
    final chat = _FakeChatRepository();
    await _pumpInbox(tester, chat);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Decline'));
    await tester.pumpAndSettle();
    expect(find.text('Decline this request?'), findsOneWidget);
    expect(chat.declined, isNull);

    await tester.tap(find.widgetWithText(TextButton, 'Decline'));
    await tester.pumpAndSettle();
    expect(chat.declined, 'req1');
  });
}
