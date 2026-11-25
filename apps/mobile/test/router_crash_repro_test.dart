import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shuk_mobile/app.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/session.dart';
import 'package:shuk_mobile/features/preferences/preferences_repository.dart';
import 'package:shuk_mobile/router/app_router.dart';

class _FakePreferencesRepository extends PreferencesRepository {
  _FakePreferencesRepository() : super(Dio());

  @override
  Future<InterestCatalog> catalog() async => const InterestCatalog(
    topics: [InterestTopic(slug: 'technology', label: 'Tech', blurb: '')],
    minSelections: 1,
  );

  @override
  Future<UserPreferences> me() async =>
      const UserPreferences(topics: ['technology'], onboardingCompleted: true);
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio());

  @override
  Future<void> persistUsername(String username) async {}

  @override
  Future<SessionState> restoreSession() async => const SessionState.visitor();
}

Future<void> _boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(
          _FakePreferencesRepository(),
        ),
        sessionProvider
            .overrideWith((ref) => SessionController(_FakeAuthRepository())),
      ],
      child: const ShukApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));

  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  await container.read(sessionProvider.notifier).adoptRegistered('tester');
  container.read(routerProvider).go('/home');
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('A: push the same location twice (double-tap chat icon)',
      (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.push('/chats');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/chats');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('B: shell -> outside -> outside again (#140586)',
      (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.push('/chats');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/notifications');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/chats');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('C: push parent then nested child', (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.push('/chats');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/chats/room/abc');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('D: push root route, pop, push again', (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.push('/notifications');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/notifications');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('E: deep push from notifications while chats in stack',
      (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.push('/chats');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/notifications');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/chats/dm/abc');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/chats/dm/def');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('F: push branch route over shell, then again with post between',
      (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.push('/communities/tech-talk');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/posts/post-1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/communities/tech-talk');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('G: go to branch, push into it, leave, push again',
      (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.go('/communities');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/communities/tech-talk');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/posts/post-1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/communities/tech-talk');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('H: push branch route, go home, push same again',
      (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.push('/communities/tech-talk');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.go('/home');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.push('/communities/tech-talk');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('I: taps racing an in-flight async redirect', (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.push('/chats');
    router.go('/home');
    router.push('/notifications');
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    router.push('/chats');
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('J: deep start at /chats/room/:id then notifications',
      (tester) async {
    await _boot(tester);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);

    router.go('/chats/room/abc');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    router.push('/notifications');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    router.go('/chats/room/abc');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('K: Share your thoughts opens communities, not a missing route',
      (tester) async {
    await _boot(tester);
    await tester.tap(find.text('Share your thoughts...'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final router = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider);
    expect(router.state.uri.path, '/communities');
    expect(find.text('Page not found'), findsNothing);
  });
}
