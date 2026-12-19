import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/session.dart';
import '../features/notifications/notification_routes.dart';
import '../features/notifications/notification_settings.dart';
import '../features/notifications/notifications_repository.dart';
import 'formatting.dart';
import 'token_store.dart';

const shukNotificationChannelId = 'shuk_notifications';
const shukNotificationChannelName = 'Shuk Notifications';
const shukNotificationChannelDescription =
    'Replies, comments, direct messages and room invites';

/// Runs in a separate isolate when a push arrives while the app is backgrounded
/// or terminated. Firebase has to be initialised there too; failures are
/// swallowed so an unconfigured build still boots.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Background FCM init failed: $e');
  }
}

/// Wraps Firebase Cloud Messaging AND local OS notifications: permissions,
/// high-priority Android notification channel, token lifecycle, retries,
/// foreground OS banners (with Socket.IO fallback), and tap deep-link routing.
class PushNotifications {
  PushNotifications(this._register, this._unregister);

  final Future<void> Function(String token, String platform) _register;
  final Future<void> Function(String token) _unregister;

  final _local = FlutterLocalNotificationsPlugin();
  final _messages = StreamController<RemoteMessage>.broadcast();
  final _openedPayloads = StreamController<Map<String, dynamic>>.broadcast();
  final Map<String, DateTime> _shownNotificationIds = {};

  Future<void>? _localInitFuture;
  Future<void>? _fcmInitFuture;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundFcmSub;

  bool _localReady = false;
  bool _fcmReady = false;
  bool _permissionAsked = false;
  bool _enabled = true;
  bool _wantsRegistered = false;
  String? _token;
  String? _registeredToken;
  int _nextLocalId = 1000;

  /// Foreground FCM pushes.
  Stream<RemoteMessage> get messages => _messages.stream;

  /// Payloads from tapped local/WebSocket-backed OS notifications.
  Stream<Map<String, dynamic>> get openedPayloads => _openedPayloads.stream;

  bool get isEnabled => _enabled;

  void setEnabled(bool value, {bool isRegistered = false}) {
    _enabled = value;
    if (!value) {
      unawaited(clearAllLocalNotifications());
      unawaited(unregister(skipRemoteIfSignedOut: !isRegistered));
    }
  }

  /// Launches when a user opens the app from a terminated state by tapping
  /// either an FCM push OR a local OS notification. Waits for FCM init if one
  /// is currently running so cold starts don't lose the initial payload.
  Future<Map<String, dynamic>?> initialLaunchData() async {
    await ensureLocalInitialized();
    try {
      final details = await _local.getNotificationAppLaunchDetails();
      if (details != null &&
          details.didNotificationLaunchApp &&
          details.notificationResponse?.payload != null) {
        final decoded = _decodePayload(details.notificationResponse!.payload!);
        if (decoded != null && decoded.isNotEmpty) return decoded;
      }
    } catch (_) {}

    if (!_fcmReady && _wantsRegistered && !kIsWeb) {
      await _initFcm();
    } else if (_fcmInitFuture != null) {
      await _fcmInitFuture;
    }

    if (!_fcmReady) return null;
    try {
      final msg = await FirebaseMessaging.instance.getInitialMessage();
      return msg?.data;
    } catch (e) {
      debugPrint('getInitialMessage failed: $e');
      return null;
    }
  }

  Future<void> ensureLocalInitialized() {
    return _localInitFuture ??= _initLocalNotifications();
  }

  Future<void> _initLocalNotifications() async {
    if (_localReady) return;
    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const linuxSettings = LinuxInitializationSettings(
        defaultActionName: 'Open notification',
      );
      const windowsSettings = WindowsInitializationSettings(
        appName: 'Shuk',
        appUserModelId: 'com.shuk.shuk_mobile',
        guid: 'd9f1a0a8-6b8e-48e4-9b1f-54e9c7a89f21',
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
        linux: linuxSettings,
        windows: windowsSettings,
      );

      await _local.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          final raw = response.payload;
          if (raw == null || raw.isEmpty) return;
          final parsed = _decodePayload(raw);
          if (parsed != null) _openedPayloads.add(parsed);
        },
      );

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _local
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidPlugin?.createNotificationChannel(
          const AndroidNotificationChannel(
            shukNotificationChannelId,
            shukNotificationChannelName,
            description: shukNotificationChannelDescription,
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
          ),
        );
      }
      _localReady = true;
    } catch (e) {
      debugPrint('Local notifications init skipped/failed: $e');
    }
  }

  Future<void> initialize() async {
    _wantsRegistered = true;
    await ensureLocalInitialized();
    if (!_enabled) return;
    await _initFcm();
    await ensureRegistered();
  }

  Future<void> ensureRegistered() async {
    _wantsRegistered = true;
    if (!_enabled) return;
    if (!_fcmReady || _token == null) {
      await _initFcm();
    }
    await registerCurrentToken();
  }

  Future<void> _initFcm() {
    final pending = _fcmInitFuture;
    if (pending != null) return pending;
    final run = _doInitFcm().whenComplete(() {
      if (identical(_fcmInitFuture, pending)) {
        _fcmInitFuture = null;
      } else {
        _fcmInitFuture = null;
      }
    });
    _fcmInitFuture = run;
    return run;
  }

  Future<void> _doInitFcm() async {
    try {
      if (Firebase.apps.isEmpty) {
        if (kIsWeb) {
          // Web requires explicit FirebaseOptions; if none were bundled, skip
          // FCM without poisoning the app and rely on live WebSocket/browser alerts.
          return;
        }
        await Firebase.initializeApp();
      }
      _fcmReady = true;
    } catch (e) {
      debugPrint('Firebase init skipped/failed: $e');
      return;
    }

    final messaging = FirebaseMessaging.instance;

    if (!_permissionAsked || _token == null) {
      _permissionAsked = true;
      try {
        await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          await _local
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission();
        } else if (!kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.iOS ||
                defaultTargetPlatform == TargetPlatform.macOS)) {
          await messaging.setForegroundNotificationPresentationOptions(
            alert: true,
            badge: true,
            sound: true,
          );
        }
      } catch (e) {
        debugPrint('Notification permission request failed: $e');
      }
    }

    _tokenRefreshSub ??= messaging.onTokenRefresh.listen((token) async {
      _token = token;
      _registeredToken = null;
      if (!_enabled || !_wantsRegistered) return;
      await registerCurrentToken();
    });

    _foregroundFcmSub ??= FirebaseMessaging.onMessage.listen((message) {
      _messages.add(message);
      if (_enabled) {
        unawaited(showRemoteMessage(message));
      }
    });

    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        // iOS requires APNs readiness before getToken() succeeds on physical devices.
        await messaging.getAPNSToken().catchError((_) => null);
      }
      final fetched = await messaging.getToken();
      if (fetched != null && fetched.isNotEmpty) {
        _token = fetched;
      }
    } catch (e) {
      debugPrint('Could not obtain FCM token yet: $e');
    }
  }

  Future<void> registerCurrentToken() async {
    final token = _token;
    if (!_fcmReady ||
        token == null ||
        token.isEmpty ||
        !_enabled ||
        !_wantsRegistered) {
      return;
    }
    if (_registeredToken == token) return;
    try {
      await _register(token, _platform);
      _registeredToken = token;
    } catch (e) {
      debugPrint('Could not register FCM token: $e');
    }
  }

  /// Displays a real OS notification banner when a push arrives in the
  /// foreground (or via live WebSocket), deduped by notification id so both
  /// channels never double-notify for the same event.
  Future<void> showRemoteMessage(RemoteMessage message) async {
    final data = message.data;
    final id = data['notificationId'] as String?;
    final type = data['type'] as String? ?? '';
    final payload = payloadFromPush(data);
    final copy = notificationAlertCopy(type, payload);
    final title = (message.notification?.title ?? '').trim().isNotEmpty
        ? message.notification!.title!.trim()
        : copy.title;
    final body = (message.notification?.body ?? '').trim().isNotEmpty
        ? message.notification!.body!.trim()
        : copy.body;
    await showLocalAlert(
      dedupeKey: id,
      title: title,
      body: body,
      data: data,
    );
  }

  Future<void> showLiveNotification(Map<String, dynamic> notification) async {
    if (!_enabled) return;
    final id = notification['id'] as String?;
    final type = notification['type'] as String? ?? '';
    final payload = asMap(notification['payload']) ?? const <String, dynamic>{};
    final copy = notificationAlertCopy(type, payload);
    final data = <String, dynamic>{
      'notificationId': ?id,
      'type': type,
      ...payload,
    };
    await showLocalAlert(
      dedupeKey: id,
      title: copy.title,
      body: copy.body,
      data: data,
    );
  }

  Future<void> showLocalAlert({
    String? dedupeKey,
    required String title,
    required String body,
    Map<String, dynamic> data = const {},
  }) async {
    if (!_enabled) return;
    if (dedupeKey != null && dedupeKey.isNotEmpty) {
      if (!markAlertDisplayed(dedupeKey)) return;
    }
    await ensureLocalInitialized();
    if (!_localReady) return;
    final notifyId = dedupeKey != null && dedupeKey.isNotEmpty
        ? _stableNotificationIntId(dedupeKey)
        : _nextLocalId++;
    try {
      await _local.show(
        id: notifyId,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            shukNotificationChannelId,
            shukNotificationChannelName,
            channelDescription: shukNotificationChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentList: true,
            presentSound: true,
            presentBadge: true,
          ),
          macOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentList: true,
            presentSound: true,
          ),
        ),
        payload: jsonEncode(data),
      );
    } catch (e) {
      debugPrint('Showing local notification failed: $e');
    }
  }

  /// Tracks recently displayed notification IDs so FCM + WebSocket do not
  /// show duplicate banners for the same event.
  bool markAlertDisplayed(String key) {
    final now = DateTime.now();
    _shownNotificationIds.removeWhere(
      (_, ts) => now.difference(ts).inSeconds > 60,
    );
    if (_shownNotificationIds.containsKey(key)) return false;
    _shownNotificationIds[key] = now;
    return true;
  }

  Future<void> clearAllLocalNotifications() async {
    if (!_localReady) return;
    try {
      await _local.cancelAll();
    } catch (_) {}
  }

  Future<void> clearLocalNotification(String notificationId) async {
    if (!_localReady || notificationId.isEmpty) return;
    try {
      await _local.cancel(id: _stableNotificationIntId(notificationId));
    } catch (_) {}
  }

  /// Best-effort detach of this device from the account signing out or pausing
  /// notifications. Clears [_registeredToken] immediately so re-enabling
  /// registers cleanly again.
  Future<void> unregister({bool skipRemoteIfSignedOut = true}) async {
    _wantsRegistered = false;
    final token = _token;
    final hadRegistered = _registeredToken != null;
    _registeredToken = null;
    if (token == null || !hadRegistered && skipRemoteIfSignedOut) {
      return;
    }
    try {
      await _unregister(token);
    } catch (e) {
      debugPrint('Could not unregister FCM token: $e');
    }
  }

  void dispose() {
    unawaited(_tokenRefreshSub?.cancel() ?? Future<void>.value());
    unawaited(_foregroundFcmSub?.cancel() ?? Future<void>.value());
    _messages.close();
    _openedPayloads.close();
  }

  static int _stableNotificationIntId(String id) {
    var hash = 0x811c9dc5;
    for (final codeUnit in id.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  static Map<String, dynamic>? _decodePayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return asMap(decoded);
    } catch (_) {
      return null;
    }
  }

  String get _platform {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return 'ios';
      default:
        return 'android';
    }
  }
}

/// Lives for the whole app and follows the session: push is only wired up
/// while somebody is signed in, and the token is detached right before sign-out
/// so the DELETE request still carries a valid bearer token.
final pushNotificationsProvider = Provider<PushNotifications>((ref) {
  final repo = ref.watch(notificationsRepositoryProvider);
  final push = PushNotifications(repo.registerDevice, repo.removeDevice);

  bool shouldRegister() =>
      ref.read(sessionProvider).isRegistered &&
      ref.read(notificationSettingsProvider);

  void sync() {
    if (shouldRegister()) {
      unawaited(push.initialize());
    } else {
      unawaited(push.unregister());
    }
  }

  TokenStore.beforeLogout = () => push.unregister(skipRemoteIfSignedOut: false);

  push.setEnabled(
    ref.read(notificationSettingsProvider),
    isRegistered: ref.read(sessionProvider).isRegistered,
  );
  unawaited(push.ensureLocalInitialized());
  sync();
  ref.listen<SessionState>(sessionProvider, (_, _) => sync());
  ref.listen<bool>(notificationSettingsProvider, (_, enabled) {
    push.setEnabled(
      enabled,
      isRegistered: ref.read(sessionProvider).isRegistered,
    );
    sync();
  });
  ref.onDispose(() {
    TokenStore.beforeLogout = null;
    push.dispose();
  });
  return push;
});
