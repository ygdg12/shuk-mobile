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
  Future<List<Map<String, dynamic>>> listRooms() async => [
        {
          'roomId': 'room_abc',
          'name': 'Design Explorers',
          'description': 'A room for design chats',
          'role': 'owner',
          'isPrivate': true,
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> listConversations() async => [
        {
          'id': 'conv1',
          'peer': {
            'id': 'u3',
            'username': 'charlie',
            'avatarUrl': null,
          },
          'lastMessageAt': '2026-11-28T12:00:00Z',
          'lastMessage': 'Hey, how are you doing?',
        },
      ];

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
      GoRoute(
        path: '/chats/dm/:id',
        builder: (_, _) => const Scaffold(body: Text('dm-open')),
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

  testWidgets('inbox displays both room requests at the top and conversation messages below', (
    tester,
  ) async {
    final chat = _FakeChatRepository();
    await _pumpInbox(tester, chat);

    // Room request header & items at the top
    expect(find.text('ROOM REQUESTS'), findsOneWidget);
    expect(find.text('u/alice'), findsOneWidget);

    // Messages / Conversations section below
    expect(find.text('MESSAGES'), findsOneWidget);
    expect(find.text('u/charlie'), findsOneWidget);
    expect(find.text('Hey, how are you doing?'), findsOneWidget);

    // Tap on conversation opens direct message thread
    await tester.tap(find.text('u/charlie'));
    await tester.pumpAndSettle();
    expect(find.text('dm-open'), findsOneWidget);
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

  testWidgets('switching to Rooms tab displays room requests and rooms user is in', (
    tester,
  ) async {
    final chat = _FakeChatRepository();
    await _pumpInbox(tester, chat);

    // Switch to Rooms tab
    await tester.tap(find.text('Rooms'));
    await tester.pumpAndSettle();

    // Verifies pending room requests are shown on Rooms tab
    expect(find.text('ROOM REQUESTS'), findsOneWidget);
    expect(find.text('u/alice'), findsOneWidget);

    // Verifies user's rooms section is shown
    expect(find.text('ROOMS'), findsOneWidget);
    expect(find.text('Design Explorers'), findsOneWidget);
    expect(find.text('A room for design chats'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);

    // Tapping on a room opens that room
    await tester.tap(find.text('Design Explorers'));
    await tester.pumpAndSettle();
    expect(find.text('room-open'), findsOneWidget);
  });
}
