import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shuk_mobile/core/theme.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/session.dart';
import 'package:shuk_mobile/features/preferences/preferences_repository.dart';
import 'package:shuk_mobile/features/preferences/screens/interests_screen.dart';

class _FakePreferencesRepository extends PreferencesRepository {
  _FakePreferencesRepository() : super(Dio());

  List<InterestTopic> topics = const [
    InterestTopic(slug: 'technology', label: 'Technology', blurb: 'Gadgets'),
    InterestTopic(slug: 'gaming', label: 'Gaming', blurb: 'Consoles'),
    InterestTopic(slug: 'music', label: 'Music', blurb: 'Albums'),
    InterestTopic(slug: 'books', label: 'Books', blurb: 'Reading'),
  ];

  int minSelections = 3;
  UserPreferences stored = const UserPreferences(
    topics: [],
    onboardingCompleted: false,
  );
  List<String>? savedTopics;

  /// When set, the save fails the way the API rejects a bad topic list.
  String? saveMessage;

  /// When set, reading the member's saved topics fails. This is what a brand-new
  /// signup looks like if the request goes out before the token is attached.
  String? loadMessage;

  @override
  Future<InterestCatalog> catalog() async => InterestCatalog(
    topics: topics,
    minSelections: minSelections,
  );

  @override
  Future<UserPreferences> me() async {
    if (loadMessage != null) {
      final request = RequestOptions(path: '/preferences/me');
      throw DioException(
        requestOptions: request,
        response: Response(
          requestOptions: request,
          statusCode: 401,
          data: {'message': loadMessage},
        ),
      );
    }
    return stored;
  }

  @override
  Future<UserPreferences> save(
    List<String> topics, {
    bool completeOnboarding = true,
  }) async {
    if (saveMessage != null) {
      final request = RequestOptions(path: '/preferences/me');
      throw DioException(
        requestOptions: request,
        response: Response(
          requestOptions: request,
          statusCode: 400,
          data: {'message': saveMessage},
        ),
      );
    }
    savedTopics = topics;
    stored = UserPreferences(topics: topics, onboardingCompleted: true);
    return stored;
  }
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio());

  @override
  Future<void> persistUsername(String username) async {}

  @override
  Future<SessionState> restoreSession() async =>
      const SessionState(kind: SessionKind.registered, username: 'tiger');
}

Future<void> _pumpInterests(
  WidgetTester tester,
  _FakePreferencesRepository repo, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/interests',
    routes: [
      GoRoute(
        path: '/interests',
        builder: (_, _) => const InterestsScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (_, _) => const Scaffold(body: Text('home')),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => SessionController(_FakeAuthRepository())),
      ],
      child: MaterialApp.router(
        theme: buildTheme(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapTopics(WidgetTester tester, List<String> labels) async {
  for (final label in labels) {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('new members cannot continue before picking three topics', (
    tester,
  ) async {
    final repo = _FakePreferencesRepository();
    await _pumpInterests(tester, repo);

    expect(find.text('Pick your interests'), findsOneWidget);
    expect(find.text('Pick 3 more to continue'), findsOneWidget);

    await tester.tap(find.text('Start exploring'));
    await tester.pumpAndSettle();

    // Refused locally: nothing was sent and the reason is on screen.
    expect(repo.savedTopics, isNull);
    expect(find.text('Pick at least 3 topics'), findsOneWidget);

    await _tapTopics(tester, ['Technology', 'Gaming']);
    expect(find.text('Pick 1 more to continue'), findsOneWidget);

    await _tapTopics(tester, ['Music']);
    expect(find.text('3 of 4 selected'), findsOneWidget);
  });

  testWidgets('saving sends the selection and moves on to the feed', (
    tester,
  ) async {
    final repo = _FakePreferencesRepository();
    await _pumpInterests(tester, repo);

    await _tapTopics(tester, ['Technology', 'Gaming', 'Music']);
    await tester.tap(find.text('Start exploring'));
    await tester.pumpAndSettle();

    expect(repo.savedTopics, ['technology', 'gaming', 'music']);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('tapping a selected topic again removes it', (tester) async {
    final repo = _FakePreferencesRepository();
    await _pumpInterests(tester, repo);

    await _tapTopics(tester, ['Technology', 'Gaming', 'Music']);
    await _tapTopics(tester, ['Gaming']);

    expect(find.text('Pick 1 more to continue'), findsOneWidget);
  });

  testWidgets('an existing member sees their saved topics preselected', (
    tester,
  ) async {
    final repo = _FakePreferencesRepository()
      ..stored = const UserPreferences(
        topics: ['technology', 'gaming', 'music'],
        onboardingCompleted: true,
      );
    await _pumpInterests(tester, repo);

    expect(find.text('Your interests'), findsOneWidget);
    expect(find.text('3 of 4 selected'), findsOneWidget);

    await tester.tap(find.text('Books'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save interests'));
    await tester.pumpAndSettle();

    expect(repo.savedTopics, [
      'technology',
      'gaming',
      'music',
      'books',
    ]);
  });

  testWidgets('the picker still lists topics when saved topics fail to load', (
    tester,
  ) async {
    final repo = _FakePreferencesRepository()
      ..loadMessage = 'Missing bearer token';
    await _pumpInterests(tester, repo);

    // The catalog is public, so a 401 on the member's own preferences must not
    // replace the picker with the generic error screen.
    expect(find.text('Something went wrong'), findsNothing);
    expect(find.text('Pick your interests'), findsOneWidget);
    expect(find.text('Technology'), findsOneWidget);

    await _tapTopics(tester, ['Technology', 'Gaming', 'Music']);
    await tester.tap(find.text('Start exploring'));
    await tester.pumpAndSettle();

    expect(repo.savedTopics, ['technology', 'gaming', 'music']);
  });

  testWidgets('a rejected save keeps the member on the picker', (tester) async {
    final repo = _FakePreferencesRepository()
      ..saveMessage = 'Unknown interest topic(s): mystery';
    await _pumpInterests(tester, repo);

    await _tapTopics(tester, ['Technology', 'Gaming', 'Music']);
    await tester.tap(find.text('Start exploring'));
    await tester.pumpAndSettle();

    expect(find.text('Unknown interest topic(s): mystery'), findsOneWidget);
    expect(find.text('home'), findsNothing);
  });

  testWidgets('the picker does not overflow on a small screen', (tester) async {
    await _pumpInterests(
      tester,
      _FakePreferencesRepository(),
      size: const Size(320, 640),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Start exploring'), findsOneWidget);
  });
}
