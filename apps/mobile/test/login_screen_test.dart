import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shuk_mobile/core/theme.dart';
import 'package:shuk_mobile/core/ui/shuk_logo.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/screens/login_screen.dart';
import 'package:shuk_mobile/features/auth/session.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio());

  String? sentUsername;
  String? sentEmail;
  String? sentPassword;

  /// Username the API reports back, standing in for the token claim.
  String? resolvedUsername;

  @override
  Future<String?> login({
    String? username,
    String? email,
    required String password,
  }) async {
    sentUsername = username;
    sentEmail = email;
    sentPassword = password;
    return resolvedUsername;
  }

  @override
  Future<void> persistUsername(String username) async {}

  @override
  Future<SessionState> restoreSession() async => const SessionState.visitor();
}

Future<void> _pumpLogin(
  WidgetTester tester,
  _FakeAuthRepository repo, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/home',
        builder: (_, _) => const Scaffold(body: Text('home')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp.router(
        theme: buildTheme(),
        darkTheme: buildDarkTheme(),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders neumorphic sign-in fields and elements', (
    tester,
  ) async {
    await _pumpLogin(tester, _FakeAuthRepository());

    expect(find.byType(ShukLogo), findsOneWidget);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.text('Username or Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Remember Me'), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('OR CONTINUE WITH'), findsOneWidget);
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.text('Continue as guest'), findsOneWidget);
  });

  testWidgets('email sign-in automatically detects email and sends email field', (
    tester,
  ) async {
    final repo = _FakeAuthRepository()..resolvedUsername = 'happy_tiger_482';
    await _pumpLogin(tester, repo);

    await tester.enterText(find.byType(TextField).first, 'alice@example.com');
    await tester.enterText(find.byType(TextField).last, 'secret123');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(repo.sentEmail, 'alice@example.com');
    expect(repo.sentUsername, isNull);
    expect(repo.sentPassword, 'secret123');
  });

  testWidgets('the session shows the real username, not the typed email', (
    tester,
  ) async {
    final repo = _FakeAuthRepository()..resolvedUsername = 'happy_tiger_482';
    await _pumpLogin(tester, repo);

    await tester.enterText(find.byType(TextField).first, 'alice@example.com');
    await tester.enterText(find.byType(TextField).last, 'secret123');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    final session = ProviderScope.containerOf(
      tester.element(find.text('home')),
    ).read(sessionProvider);
    expect(session.isRegistered, isTrue);
    expect(session.displayName, 'happy_tiger_482');
  });

  testWidgets('rejects a malformed email before calling the API', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    await _pumpLogin(tester, repo);

    await tester.enterText(find.byType(TextField).first, 'not-an-email@');
    await tester.enterText(find.byType(TextField).last, 'secret123');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.textContaining('valid email'), findsOneWidget);
    expect(repo.sentEmail, isNull);
  });

  testWidgets('username sign-in still sends the username field', (
    tester,
  ) async {
    final repo = _FakeAuthRepository()..resolvedUsername = 'happy_tiger_482';
    await _pumpLogin(tester, repo);

    await tester.enterText(find.byType(TextField).first, 'happy_tiger_482');
    await tester.enterText(find.byType(TextField).last, 'secret123');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(repo.sentUsername, 'happy_tiger_482');
    expect(repo.sentEmail, isNull);
  });

  testWidgets('an invalid username is rejected with guidance', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    await _pumpLogin(tester, repo);

    await tester.enterText(find.byType(TextField).first, 'ab'); // too short
    await tester.enterText(find.byType(TextField).last, 'secret123');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.textContaining('3–20 characters'), findsOneWidget);
    expect(repo.sentUsername, isNull);
  });

  testWidgets('toggles Remember Me checkbox', (
    tester,
  ) async {
    await _pumpLogin(tester, _FakeAuthRepository());

    // Initially checked
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    // Tap to uncheck
    await tester.tap(find.text('Remember Me'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsNothing);

    // Tap to check again
    await tester.tap(find.text('Remember Me'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('the form does not overflow at a large text scale', (
    tester,
  ) async {
    await _pumpLogin(
      tester,
      _FakeAuthRepository(),
      size: const Size(320, 640),
      textScale: 1.8,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Login'), findsOneWidget);
  });
}
