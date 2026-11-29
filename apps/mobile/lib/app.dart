import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/formatting.dart';
import 'core/push_notifications.dart';
import 'core/realtime_client.dart';
import 'core/theme.dart';
import 'features/auth/session.dart';
import 'features/notifications/notification_routes.dart';
import 'features/notifications/notifications_controller.dart';
import 'features/notifications/notifications_repository.dart';
import 'router/app_router.dart';

class ShukApp extends ConsumerStatefulWidget {
  const ShukApp({super.key});

  @override
  ConsumerState<ShukApp> createState() => _ShukAppState();
}

class _ShukAppState extends ConsumerState<ShukApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<RemoteMessage>? _pushSub;
  StreamSubscription<RemoteMessage>? _openedSub;

  @override
  void initState() {
    super.initState();
    final push = ref.read(pushNotificationsProvider);
    _pushSub = push.messages.listen(_showPush);
    _openedSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      unawaited(_openFromPush(message.data));
    });
    unawaited(
      push.initialMessage().then((message) async {
        if (message == null) return;
        await ref.read(sessionProvider.notifier).restored;
        unawaited(_openFromPush(message.data));
      }),
    );
  }

  Future<void> _openFromPush(Map<String, dynamic> data) async {
    if (!mounted) return;
    await ref.read(sessionProvider.notifier).restored;
    if (!mounted || !ref.read(sessionProvider).isRegistered) return;
    final route = await _routeFromPush(data);
    final id = data['notificationId'] as String?;
    if (id != null) {
      unawaited(ref.read(notificationsProvider.notifier).markRead(id));
    }
    unawaited(ref.read(notificationsProvider.notifier).refresh());
    if (!mounted || route == null) return;
    ref.read(routerProvider).push(route);
  }

  Future<String?> _routeFromPush(Map<String, dynamic> data) async {
    final type = data['type'] as String? ?? '';
    final direct = routeForNotification(type, payloadFromPush(data));
    if (direct != null) return direct;

    final id = data['notificationId'] as String?;
    if (id == null) return '/notifications';
    try {
      final notification = await ref
          .read(notificationsRepositoryProvider)
          .get(id);
      return routeForNotification(
            notification['type'] as String? ?? type,
            asMap(notification['payload']) ?? const {},
          ) ??
          '/notifications';
    } catch (_) {
      return '/notifications';
    }
  }

  @override
  void dispose() {
    _pushSub?.cancel();
    _openedSub?.cancel();
    super.dispose();
  }

  void _showPush(RemoteMessage message) {
    unawaited(ref.read(notificationsProvider.notifier).refresh());
    final notification = message.notification;
    final text = notification?.title ?? message.data['type'] as String?;
    if (text == null) return;
    _messengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () => unawaited(_openFromPush(message.data)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Watching keeps the chat sockets alive for as long as the app is up; the
    // session provider inside it decides when there is anything to connect
    // for, so a visitor never opens a connection at all.
    ref.watch(realtimeProvider);
    // Also keeps the FCM token registered while signed in.
    ref.watch(pushNotificationsProvider);
    final router = ref.watch(routerProvider);
    final themeName = ref.watch(selectedThemeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final palette = paletteByName(themeName) ?? appPalettes.first;
    return MaterialApp.router(
      scaffoldMessengerKey: _messengerKey,
      title: 'Shuk',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(
        palette.isDark ? palette.withBrightness(Brightness.light) : palette,
      ),
      darkTheme: buildDarkTheme(palette),
      themeMode: palette.isDark ? ThemeMode.dark : themeMode,
      routerConfig: router,
    );
  }
}
