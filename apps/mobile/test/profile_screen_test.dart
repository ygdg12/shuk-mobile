import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shuk_mobile/core/theme.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/session.dart';
import 'package:shuk_mobile/features/preferences/preferences_repository.dart';
import 'package:shuk_mobile/features/users/screens/profile_screen.dart';
import 'package:shuk_mobile/features/users/users_repository.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({this.registered = true}) : super(Dio());

  final bool registered;

  @override
  Future<void> persistUsername(String username) async {}

  @override
  Future<SessionState> restoreSession() async =>
      registered
          ? const SessionState(kind: SessionKind.registered, username: 'tiger')
          : const SessionState.visitor();
}

class _FakePreferencesRepository extends PreferencesRepository {
  _FakePreferencesRepository() : super(Dio());

  @override
  Future<InterestCatalog> catalog() async =>
      const InterestCatalog(topics: [], minSelections: 3);

  @override
  Future<UserPreferences> me() async =>
      const UserPreferences(topics: ['technology'], onboardingCompleted: true);
}

class _FakeUsersRepository extends UsersRepository {
  _FakeUsersRepository() : super(Dio());

  int meCalls = 0;

  @override
  Future<Map<String, dynamic>> me() async {
    meCalls++;
    return {
      'id': 'u1',
      'username': 'tiger',
      'bio': 'Keeps the feed honest.',
      'karmaScore': 1234,
      'createdAt': '2024-03-01T10:00:00.000Z',
    };
  }
}

/// Pumps the profile tab at a handset size. The default 800x600 surface is
/// wide and short, so it would miss a layout that only breaks on a phone.
Future<void> _pumpProfile(
  WidgetTester tester,
  _FakeUsersRepository users, {
  bool registered = true,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/profile',
    routes: [
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(
        path: '/interests',
        builder: (_, _) => const Scaffold(body: Text('interests')),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => const Scaffold(body: Text('login')),
      ),
      GoRoute(
        path: '/signup',
        builder: (_, _) => const Scaffold(body: Text('signup')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(
          _FakePreferencesRepository(),
        ),
        usersRepositoryProvider.overrideWithValue(users),
        sessionProvider.overrideWith(
          (ref) => SessionController(_FakeAuthRepository(registered: registered)),
        ),
      ],
      child: MaterialApp.router(theme: buildTheme(), routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the signed-in profile lays out end to end', (tester) async {
    final users = _FakeUsersRepository();
    await _pumpProfile(tester, users);

    expect(users.meCalls, greaterThan(0));
    expect(find.text('u/tiger'), findsOneWidget);
    expect(find.text('Keeps the feed honest.'), findsOneWidget);
    expect(find.text('karma points'), findsNothing);
    expect(find.text('karma point'), findsNothing);

    // Every panel, including the translated stack that rides over the header,
    // has to lay out inside the viewport. A negative inset here is what used
    // to blow up with a RenderPadding assertion.
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a visitor still gets the signed-out profile', (tester) async {
    await _pumpProfile(tester, _FakeUsersRepository(), registered: false);

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.text('An account unlocks'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
