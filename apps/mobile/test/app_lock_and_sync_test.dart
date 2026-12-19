import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shuk_mobile/core/app_lock.dart';
import 'package:shuk_mobile/core/auto_refresh.dart';
import 'package:shuk_mobile/core/push_notifications.dart';
import 'package:shuk_mobile/core/realtime_client.dart';
import 'package:shuk_mobile/core/theme.dart';
import 'package:shuk_mobile/core/ui/app_lock_screen.dart';
import 'package:shuk_mobile/features/auth/auth_repository.dart';
import 'package:shuk_mobile/features/auth/session.dart';
import 'package:shuk_mobile/features/notifications/notification_settings.dart';
import 'package:shuk_mobile/features/notifications/notifications_controller.dart';
import 'package:shuk_mobile/features/notifications/notifications_repository.dart';
import 'package:shuk_mobile/features/notifications/screens/notifications_screen.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository() : super(Dio());

  @override
  Future<SessionState> restoreSession() async =>
      const SessionState(kind: SessionKind.registered, username: 'alice');
}

class _FakeNotificationsRepository extends NotificationsRepository {
  _FakeNotificationsRepository() : super(Dio());

  @override
  Future<Map<String, dynamic>> list({
    String? cursor,
    bool unreadOnly = false,
  }) async =>
      const {'data': <Map<String, dynamic>>[], 'nextCursor': null};

  @override
  Future<int> unreadCount() async => 0;

  @override
  Future<void> registerDevice(String token, String platform) async {}

  @override
  Future<void> removeDevice(String token) async {}
}

class _FakeRealtimeClient extends RealtimeClient {
  @override
  void connect() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final memorySecureStore = <String, String>{};

  setUp(() {
    memorySecureStore.clear();
    SharedPreferences.setMockInitialValues({});
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
      final key = args['key'] as String?;
      switch (call.method) {
        case 'read':
          return memorySecureStore[key];
        case 'write':
          final value = args['value'] as String?;
          if (key != null && value != null) memorySecureStore[key] = value;
          return null;
        case 'delete':
          memorySecureStore.remove(key);
          return null;
        case 'deleteAll':
          memorySecureStore.clear();
          return null;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('sha256Hex matches standard NIST vector', () {
    expect(
      sha256Hex('abc'),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('jsonDataEquals and mergeNewestPage avoid rebuild churn', () {
    final a = [
      {'id': '1', 'title': 'Hello'},
      {'id': '2', 'title': 'World'},
    ];
    final b = [
      {'id': '1', 'title': 'Hello'},
      {'id': '2', 'title': 'World'},
    ];
    expect(jsonDataEquals(a, b), isTrue);

    final fresh = [
      {'id': '3', 'title': 'Newest'},
      {'id': '1', 'title': 'Hello'},
    ];
    final existingWithTail = [
      {'id': '1', 'title': 'Hello'},
      {'id': '2', 'title': 'Older'},
    ];
    expect(
      mergeNewestPage(existingWithTail, fresh, preserveTail: false),
      fresh,
    );
    expect(
      mergeNewestPage(existingWithTail, fresh, preserveTail: true),
      [
        {'id': '3', 'title': 'Newest'},
        {'id': '1', 'title': 'Hello'},
        {'id': '2', 'title': 'Older'},
      ],
    );
  });

  test('SilentPoller polls every second without overlapping slow calls', () async {
    var inFlight = 0;
    var maxConcurrent = 0;
    var runs = 0;

    final poller = SilentPoller(
      interval: const Duration(milliseconds: 25),
      onRefresh: () async {
        inFlight++;
        if (inFlight > maxConcurrent) maxConcurrent = inFlight;
        await Future<void>.delayed(const Duration(milliseconds: 35));
        inFlight--;
        runs++;
      },
    )..start();

    await Future<void>.delayed(const Duration(milliseconds: 160));
    poller.dispose();

    expect(runs, greaterThanOrEqualTo(2));
    expect(maxConcurrent, 1);
  });

  test('AppLockController sets PIN, enforces lockout, supports biometrics & relock skip', () async {
    final prefs = await SharedPreferences.getInstance();
    var bioApproved = true;
    final lock = AppLockController(
      prefs: prefs,
      checkBiometricAvailable: () async => true,
      promptBiometric: ({reason = '', biometricOnly = true}) async =>
          bioApproved,
    );
    await lock.initialize();
    expect(lock.state.isEnabled, isFalse);
    expect(lock.state.isLocked, isFalse);

    await lock.setPin('4821');
    expect(lock.state.pinEnabled, isTrue);
    expect(lock.state.isLocked, isFalse);
    expect(memorySecureStore.values.any((v) => v.contains('4821')), isFalse);

    // Pauses lock when active, except inside runWithoutRelock (e.g. image picker).
    await lock.runWithoutRelock(() async {
      lock.onAppPaused();
    });
    expect(lock.state.isLocked, isFalse);

    lock.onAppPaused();
    expect(lock.state.isLocked, isTrue);

    // 5 failed attempts trigger cooldown.
    for (var i = 0; i < 5; i++) {
      expect(await lock.verifyPin('0000'), isFalse);
    }
    expect(lock.state.remainingLockoutSeconds, greaterThan(0));
    // Locked out even for right PIN until cooldown expires.
    expect(await lock.verifyPin('4821'), isFalse);

    // Enable biometrics and verify unlock.
    expect(await lock.toggleBiometrics(true), isTrue);
    expect(lock.state.biometricsEnabled, isTrue);
    lock.lockNow();
    expect(lock.state.isLocked, isTrue);

    bioApproved = false;
    expect(await lock.unlockWithBiometrics(), isFalse);
    expect(lock.state.isLocked, isTrue);

    bioApproved = true;
    expect(await lock.unlockWithBiometrics(), isTrue);
    expect(lock.state.isLocked, isFalse);

    // Disabling PIN requires matching PIN when supplied.
    expect(await lock.disablePin(currentPin: '9999'), isFalse);
    expect(await lock.disablePin(currentPin: '4821'), isTrue);
    expect(lock.state.pinEnabled, isFalse);
  });

  testWidgets('AppLockOverlay verifies PIN digits and unlocks', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final lock = AppLockController(
      prefs: prefs,
      checkBiometricAvailable: () async => false,
    );
    await lock.setPin('1234');
    lock.lockNow();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appLockProvider.overrideWith((_) => lock)],
        child: MaterialApp(
          theme: buildTheme(),
          home: const AppLockOverlay(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Enter your PIN'), findsOneWidget);

    for (final digit in ['9', '9', '9', '9']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pump();
    expect(find.text('Incorrect PIN. Please try again.'), findsOneWidget);
    expect(lock.state.isLocked, isTrue);

    for (final digit in ['1', '2', '3', '4']) {
      await tester.tap(find.text(digit));
      await tester.pump();
    }
    await tester.pump();
    expect(lock.state.isLocked, isFalse);
  });

  testWidgets('Notifications screen toggle turns notifications on and off', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final repo = _FakeNotificationsRepository();
    final realtime = _FakeRealtimeClient();
    final push = PushNotifications((_, _) async {}, (_) async {});
    final settings = NotificationSettingsNotifier(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          notificationsRepositoryProvider.overrideWithValue(repo),
          realtimeProvider.overrideWithValue(realtime),
          pushNotificationsProvider.overrideWithValue(push),
          notificationSettingsProvider.overrideWith((_) => settings),
          sessionProvider.overrideWith(
            (_) => SessionController(_FakeAuthRepository()),
          ),
          notificationsProvider.overrideWith(
            (_) => NotificationsController(
              repo,
              realtime.notificationEvents,
              true,
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const NotificationsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(settings.state, isTrue);
    expect(find.textContaining('Notifications are off'), findsNothing);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(settings.state, isFalse);
    expect(prefs.getBool('notifications_enabled'), isFalse);
    expect(find.textContaining('Notifications are off'), findsOneWidget);

    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();

    expect(settings.state, isTrue);
    expect(prefs.getBool('notifications_enabled'), isTrue);
    expect(find.textContaining('Notifications are off'), findsNothing);
  });
}

