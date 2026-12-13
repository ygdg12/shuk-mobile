import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shuk_mobile/core/theme.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/session.dart';
import 'package:shuk_mobile/features/chat/chat_repository.dart';
import 'package:shuk_mobile/features/preferences/preferences_repository.dart';
import 'package:shuk_mobile/features/users/screens/user_profile_screen.dart';
import 'package:shuk_mobile/features/users/users_repository.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio());

  @override
  Future<void> persistUsername(String username) async {}

  @override
  Future<SessionState> restoreSession() async =>
      const SessionState(kind: SessionKind.registered, username: 'tiger');
}

class _FakeUsersRepository extends UsersRepository {
  _FakeUsersRepository() : super(Dio());

  @override
  Future<Map<String, dynamic>> profile(String username) async => {
        'id': 'u2',
        'username': username,
        'bio': 'Builds things.',
        'karmaScore': 42,
        'createdAt': '2024-05-05T00:00:00.000Z',
      };
}

class _FakePreferencesRepository extends PreferencesRepository {
  _FakePreferencesRepository() : super(Dio());

  @override
  Future<InterestCatalog> catalog() async =>
      const InterestCatalog(topics: [], minSelections: 3);

  @override
  Future<UserPreferences> me() async =>
      const UserPreferences(topics: [], onboardingCompleted: true);
}

/// Chat REST that records what the profile screen asked for instead of
/// touching the network, so both action buttons can be proven end to end.
class _FakeChatRepository extends ChatRepository {
  _FakeChatRepository() : super(Dio());

  String? startedWith;
  String? requestedUsername;
  String? requestedRoomName;

  @override
  Future<Map<String, dynamic>> startConversation(String username) async {
    startedWith = username;
    return {'id': 'conv1'};
  }

  @override
  Future<Map<String, dynamic>> createRoomRequest({
    required String username,
    required String name,
    String? description,
    bool isPrivate = true,
  }) async {
    requestedUsername = username;
    requestedRoomName = name;
    // The room does not exist yet: the answer is the pending request.
    return {'id': 'req1', 'status': 'pending'};
  }
}

/// Pumps `/u/:username` on a handset-sized surface with every dependency the
/// screen reaches for replaced by a fake.
Future<void> _pumpProfile(
  WidgetTester tester,
  _FakeChatRepository chat, {
  required String location,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/u/:username',
        builder: (_, s) =>
            UserProfileScreen(username: s.pathParameters['username']!),
      ),
      GoRoute(
        path: '/chats/dm/:id',
        builder: (_, _) => const Scaffold(body: Text('dm-open')),
      ),
      GoRoute(
        path: '/chats/room/:id',
        builder: (_, _) => const Scaffold(body: Text('room-open')),
      ),
      GoRoute(
        path: '/profile',
        builder: (_, _) => const Scaffold(body: Text('my-profile')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(
          _FakePreferencesRepository(),
        ),
        usersRepositoryProvider.overrideWithValue(_FakeUsersRepository()),
        chatRepositoryProvider.overrideWithValue(chat),
        sessionProvider
            .overrideWith((ref) => SessionController(_FakeAuthRepository())),
      ],
      child: MaterialApp.router(theme: buildTheme(), routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('another member’s profile offers a message and a room',
      (tester) async {
    await _pumpProfile(
      tester,
      _FakeChatRepository(),
      location: '/u/demo_user',
    );

    // Twice: the app bar title and the gradient header's own label.
    expect(find.text('u/demo_user'), findsNWidgets(2));
    expect(find.text('Builds things.'), findsOneWidget);
    expect(find.text('karma points'), findsNothing);
    expect(find.text('karma point'), findsNothing);
    expect(find.text('Send message'), findsOneWidget);
    expect(find.text('Create a room'), findsOneWidget);
    final sendTop = tester.getTopLeft(find.text('Send message')).dy;
    final roomTop = tester.getTopLeft(find.text('Create a room')).dy;
    expect((sendTop - roomTop).abs(), lessThan(4.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Send message opens a conversation with that member',
      (tester) async {
    final chat = _FakeChatRepository();
    await _pumpProfile(tester, chat, location: '/u/demo_user');

    await tester.tap(find.widgetWithText(FilledButton, 'Send message'));
    await tester.pumpAndSettle();

    expect(chat.startedWith, 'demo_user');
    expect(find.text('dm-open'), findsOneWidget);
  });

  testWidgets('Create a room asks that member to approve first', (tester) async {
    final chat = _FakeChatRepository();
    await _pumpProfile(tester, chat, location: '/u/demo_user');

    await tester.tap(find.widgetWithText(OutlinedButton, 'Create a room'));
    await tester.pumpAndSettle();

    // The name comes prefilled with both of you, and confirming it files a
    // request — no room exists until the profile's member approves it.
    await tester.tap(find.widgetWithText(FilledButton, 'Send request'));
    await tester.pumpAndSettle();

    expect(chat.requestedUsername, 'demo_user');
    expect(chat.requestedRoomName, 'tiger & demo_user');
    expect(find.text('room-open'), findsNothing);
    expect(find.textContaining('Request sent'), findsOneWidget);
  });

  testWidgets('your own profile points at the editable one instead',
      (tester) async {
    await _pumpProfile(tester, _FakeChatRepository(), location: '/u/tiger');

    expect(find.text('This is you — open your profile'), findsOneWidget);
    expect(find.text('Send message'), findsNothing);
    expect(find.text('Create a room'), findsNothing);

    await tester.tap(find.text('This is you — open your profile'));
    await tester.pumpAndSettle();
    expect(find.text('my-profile'), findsOneWidget);
  });
}
