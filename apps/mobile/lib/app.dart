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
  final Map<String, DateTime> _seenAlerts = {};
  StreamSubscription<RemoteMessage>? _pushSub;
  StreamSubscription<RemoteMessage>? _openedSub;
  StreamSubscription<Map<String, dynamic>>? _roomRequestSub;

  @override
  void initState() {
    super.initState();
    final push = ref.read(pushNotificationsProvider);
    _pushSub = push.messages.listen(_showPush);
    _openedSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      unawaited(_openFromPush(message.data));
    });
    _roomRequestSub = ref
        .read(realtimeProvider)
        .roomRequestEvents
        .listen(_onRoomRequest);
    unawaited(
      push.initialMessage().then((message) async {
        if (message == null) return;
        await ref.read(sessionProvider.notifier).restored;
        unawaited(_openFromPush(message.data));
      }),
    );
  }

  bool _markAlertSeen(String key) {
    final now = DateTime.now();
    _seenAlerts.removeWhere((_, ts) => now.difference(ts).inSeconds > 30);
    if (_seenAlerts.containsKey(key)) return false;
    _seenAlerts[key] = now;
    return true;
  }

  void _onRoomRequest(Map<String, dynamic> event) {
    if (!mounted || !ref.read(sessionProvider).isRegistered) return;
    final kind = event['event'] as String?;
    switch (kind) {
      case 'created':
        final request = asMap(event['request']) ?? const {};
        final id = request['id'] as String?;
        final name = request['name'] as String?;
        final requester = asMap(request['requester']) ?? const {};
        final username = requester['username'] as String?;
        final dedupeKey = 'req:${id ?? '${username ?? ''}:${name ?? ''}'}';
        if (!_markAlertSeen(dedupeKey)) return;
        final who = username != null && username.isNotEmpty
            ? 'u/$username'
            : 'Someone';
        final label = name != null && name.isNotEmpty ? '“$name”' : 'a room';
        _messengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text('$who wants to create $label with you'),
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'View',
              onPressed: () => ref.read(routerProvider).go('/inbox?tab=rooms'),
            ),
          ),
        );
      case 'accepted':
        final room = asMap(event['room']) ?? const {};
        final roomId = room['roomId'] as String?;
        final name = room['name'] as String?;
        _messengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(
              name != null && name.isNotEmpty
                  ? 'Room “$name” is ready'
                  : 'Your room request was accepted',
            ),
            duration: const Duration(seconds: 5),
            action: roomId == null
                ? null
                : SnackBarAction(
                    label: 'Open',
                    onPressed: () => ref
                        .read(routerProvider)
                        .push('/chats/room/$roomId', extra: room),
                  ),
          ),
        );
      case 'declined':
        final name = event['name'] as String?;
        _messengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(
              name != null && name.isNotEmpty
                  ? 'Room request “$name” was declined'
                  : 'Your room request was declined',
            ),
            duration: const Duration(seconds: 4),
          ),
        );
    }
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
    if (route.startsWith('/inbox')) {
      ref.read(routerProvider).go(route);
    } else {
      ref.read(routerProvider).push(route);
    }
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
    _roomRequestSub?.cancel();
    super.dispose();
  }

  void _showPush(RemoteMessage message) {
    unawaited(ref.read(notificationsProvider.notifier).refresh());
    final requestId = message.data['requestId'] as String?;
    if (requestId != null && !_markAlertSeen('req:$requestId')) return;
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
    final effectiveDark =
        palette.isDark ||
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    final lightPalette = palette.withBrightness(Brightness.light);
    final darkPalette = palette.withBrightness(Brightness.dark);
    final lightTheme = buildTheme(lightPalette);
    final darkTheme = buildTheme(darkPalette);
    ShukPaletteStore.current = effectiveDark ? darkPalette : lightPalette;
    return MaterialApp.router(
      scaffoldMessengerKey: _messengerKey,
      title: 'Shuk',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: palette.isDark ? ThemeMode.dark : themeMode,
      routerConfig: router,
    );
  }
}
