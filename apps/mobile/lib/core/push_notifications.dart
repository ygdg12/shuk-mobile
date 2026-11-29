import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/session.dart';
import '../features/notifications/notification_settings.dart';
import '../features/notifications/notifications_repository.dart';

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

/// Wraps Firebase Cloud Messaging: permission, token lifecycle and inbound
/// messages.
///
/// Every step degrades quietly when Firebase has no project configured, so the
/// app builds and runs (sans push) before the native config files are added.
class PushNotifications {
  PushNotifications(this._register, this._unregister);

  final Future<void> Function(String token, String platform) _register;
  final Future<void> Function(String token) _unregister;
  final _messages = StreamController<RemoteMessage>.broadcast();

  bool _initialized = false;
  bool _available = false;
  bool _enabled = true;
  String? _token;

  /// Foreground pushes. The OS does not show a banner itself while the app is
  /// open, so the UI listens here to surface one.
  Stream<RemoteMessage> get messages => _messages.stream;

  /// A push that launched the app from a terminated state, if any.
  Future<RemoteMessage?> initialMessage() async {
    if (!_available) return null;
    return FirebaseMessaging.instance.getInitialMessage();
  }

  void setEnabled(bool value) {
    _enabled = value;
    if (!value) unawaited(unregister());
  }

  Future<void> initialize() async {
    if (_initialized) {
      if (_enabled) await registerCurrentToken();
      return;
    }
    _initialized = true;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Firebase not configured; push notifications disabled: $e');
      return;
    }
    _available = true;

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);

    _token = await messaging.getToken();
    if (_enabled) await registerCurrentToken();

    messaging.onTokenRefresh.listen((token) async {
      _token = token;
      if (!_enabled) return;
      try {
        await _register(token, _platform);
      } catch (e) {
        debugPrint('Could not register refreshed FCM token: $e');
      }
    });

    FirebaseMessaging.onMessage.listen(_messages.add);
  }

  Future<void> registerCurrentToken() async {
    final token = _token;
    if (!_available || token == null) return;
    try {
      await _register(token, _platform);
    } catch (e) {
      debugPrint('Could not register FCM token: $e');
    }
  }

  /// Best-effort detach of this device from the account signing out. A stale
  /// token is harmless in any case: the next sign-in reassigns it.
  Future<void> unregister() async {
    final token = _token;
    if (token == null) return;
    try {
      await _unregister(token);
    } catch (e) {
      debugPrint('Could not unregister FCM token: $e');
    }
  }

  void dispose() {
    _messages.close();
  }

  String get _platform {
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
/// while somebody is signed in, and the token is detached on sign-out.
final pushNotificationsProvider = Provider<PushNotifications>((ref) {
  final repo = ref.watch(notificationsRepositoryProvider);
  final PushNotifications push = PushNotifications(
    repo.registerDevice,
    repo.removeDevice,
  );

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

  push.setEnabled(ref.read(notificationSettingsProvider));
  sync();
  ref.listen<SessionState>(sessionProvider, (previous, current) => sync());
  ref.listen<bool>(notificationSettingsProvider, (_, enabled) {
    push.setEnabled(enabled);
    sync();
  });
  ref.onDispose(push.dispose);
  return push;
});
