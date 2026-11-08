import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shuk_mobile/app.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/session.dart';
import 'package:shuk_mobile/features/preferences/preferences_repository.dart';
import 'package:shuk_mobile/features/preferences/screens/interests_screen.dart';
import 'package:shuk_mobile/router/app_router.dart';

class _FakePreferencesRepository extends PreferencesRepository {
  _FakePreferencesRepository() : super(Dio());

  @override
  Future<InterestCatalog> catalog() async => const InterestCatalog(
    topics: [
      InterestTopic(slug: 'technology', label: 'Tech', blurb: 'Gadgets'),
      InterestTopic(slug: 'gaming', label: 'Gaming', blurb: 'Consoles'),
      InterestTopic(slug: 'music', label: 'Music', blurb: 'Albums'),
    ],
    minSelections: 3,
  );

  @override
  Future<UserPreferences> me() async =>
      const UserPreferences(topics: [], onboardingCompleted: false);
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio());

  @override
  Future<void> persistUsername(String username) async {}

  @override
  Future<SessionState> restoreSession() async =>
      const SessionState.visitor();
}

void main() {
  testWidgets('signing in never forces the interests picker', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesRepositoryProvider.overrideWithValue(
            _FakePreferencesRepository(),
          ),
          sessionProvider.overrideWith((ref) => SessionController(_FakeAuthRepository())),
        ],
        child: const ShukApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Register the way the login screen does. The account has no saved
    // interests (`me()` reports onboarding incomplete), which must not gate
    // sign-in — only the signup flow navigates to the picker.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    await container.read(sessionProvider.notifier).adoptRegistered('tiger');
    container.read(routerProvider).go('/home');
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(InterestsScreen), findsNothing);
    expect(find.text('Pick your interests'), findsNothing);
  });
}
