import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shuk_mobile/core/theme.dart';
import 'package:shuk_mobile/core/ui/shuk_logo.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/screens/signup_flow_screen.dart';
import 'package:shuk_mobile/features/auth/session.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio());

  String? sentEmail;
  String? sentPassword;
  String? sentOtp;
  String? sentToken;
  String? sentUsername;
  Object? signupError;

  int suggestCallCount = 0;
  int resendCallCount = 0;

  @override
  Future<String> signup(String email, String password) async {
    if (signupError != null) throw signupError!;
    sentEmail = email;
    sentPassword = password;
    return email.toLowerCase();
  }

  @override
  Future<String> verifyEmail(String email, String code) async {
    sentOtp = code;
    return 'fake-reg-token-123';
  }

  @override
  Future<void> resendVerification(String email) async {
    resendCallCount++;
  }

  @override
  Future<String> suggestUsername() async {
    suggestCallCount++;
    return 'cool_owl_$suggestCallCount';
  }

  @override
  Future<String?> setUsername(String token, String username) async {
    sentToken = token;
    sentUsername = username;
    return username;
  }

  @override
  Future<void> persistUsername(String username) async {}

  @override
  Future<SessionState> restoreSession() async => const SessionState.visitor();
}

Future<void> _pumpSignup(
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
    initialLocation: '/signup',
    routes: [
      GoRoute(path: '/signup', builder: (_, _) => const SignupFlowScreen()),
      GoRoute(
        path: '/login',
        builder: (_, _) => const Scaffold(body: Text('login_route')),
      ),
      GoRoute(
        path: '/home',
        builder: (_, _) => const Scaffold(body: Text('home_route')),
      ),
      GoRoute(
        path: '/interests',
        builder: (_, _) => const Scaffold(body: Text('interests_route')),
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
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders step 0 neumorphic fields and elements with ShukLogo', (
    tester,
  ) async {
    await _pumpSignup(tester, _FakeAuthRepository());

    expect(find.byType(ShukLogo), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Sign up to get started'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Password (at least 8 chars)'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('OR CONTINUE WITH'), findsOneWidget);
    expect(find.text('Continue as guest'), findsOneWidget);
    expect(find.text('Already registered? '), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('validates credential mistakes client side', (tester) async {
    final repo = _FakeAuthRepository();
    await _pumpSignup(tester, repo);

    // Invalid email
    await tester.enterText(find.byType(TextField).at(0), 'invalid-email');
    await tester.enterText(find.byType(TextField).at(1), '12345678');
    await tester.enterText(find.byType(TextField).at(2), '12345678');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(repo.sentEmail, isNull);

    // Password too short
    await tester.enterText(find.byType(TextField).at(0), 'user@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'short');
    await tester.enterText(find.byType(TextField).at(2), 'short');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Password must be at least 8 characters'), findsOneWidget);

    // Passwords mismatch
    await tester.enterText(find.byType(TextField).at(1), 'password123');
    await tester.enterText(find.byType(TextField).at(2), 'passwordXYZ');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('completes full signup flow through step 1 and step 2', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    await _pumpSignup(tester, repo);

    // Step 0: Submit valid credentials
    await tester.enterText(find.byType(TextField).at(0), 'newuser@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret1234');
    await tester.enterText(find.byType(TextField).at(2), 'secret1234');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(repo.sentEmail, 'newuser@example.com');

    // Step 1: Verify Email
    expect(find.text('6-digit code'), findsOneWidget);
    expect(find.text('Verify Email'), findsNWidgets(2)); // Title & Button

    // Enter 6-digit code
    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.tap(
      find.widgetWithText(GestureDetector, 'Verify Email').first,
    );
    await tester.pumpAndSettle();

    expect(repo.sentOtp, '123456');

    // Step 2: Username selection
    expect(find.text('Pick Username'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget); // Button
    expect(find.text('cool_owl_1'), findsOneWidget);

    // Tap dice to suggest another username
    await tester.tap(find.byIcon(Icons.casino_outlined));
    await tester.pumpAndSettle();
    expect(find.text('cool_owl_2'), findsOneWidget);

    // Submit username
    await tester.tap(
      find.widgetWithText(GestureDetector, 'Create Account').first,
    );
    await tester.pumpAndSettle();

    expect(repo.sentUsername, 'cool_owl_2');
    expect(find.text('interests_route'), findsOneWidget);
  });

  testWidgets('step 0 does not overflow at a large text scale', (tester) async {
    await _pumpSignup(
      tester,
      _FakeAuthRepository(),
      size: const Size(320, 640),
      textScale: 1.8,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('step 0 does not overflow with an error on a short screen', (
    tester,
  ) async {
    await _pumpSignup(
      tester,
      _FakeAuthRepository(),
      size: const Size(390, 500),
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Enter a valid email address'), findsOneWidget);
  });

  testWidgets('a long server error does not overflow on a short screen', (
    tester,
  ) async {
    final repo = _FakeAuthRepository();
    repo.signupError = DioException(
      requestOptions: RequestOptions(path: '/auth/signup'),
      response: Response(
        requestOptions: RequestOptions(path: '/auth/signup'),
        statusCode: 503,
        data: {
          'message': 'We could not send your verification email. Check your email settings and try again.',
        },
      ),
    );
    await _pumpSignup(tester, repo, size: const Size(390, 500));
    await tester.enterText(find.byType(TextField).at(0), 'user@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret1234');
    await tester.enterText(find.byType(TextField).at(2), 'secret1234');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
