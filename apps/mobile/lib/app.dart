import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/app_lock.dart';
import 'core/formatting.dart';
import 'core/push_notifications.dart';
import 'core/realtime_client.dart';
import 'core/theme.dart';
import 'core/ui/app_lock_screen.dart';
import 'features/auth/session.dart';
import 'features/notifications/notification_routes.dart';
import 'features/notifications/notification_settings.dart';
import 'features/notifications/notifications_controller.dart';
import 'features/notifications/notifications_repository.dart';
import 'router/app_router.dart';

class ShukApp extends ConsumerStatefulWidget {
  const ShukApp({super.key});

  @override
  ConsumerState<ShukApp> createState() => _ShukAppState();
}

class _ShukAppState extends ConsumerState<ShukApp>
    with WidgetsBindingObserver {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final Map<String, DateTime> _seenAlerts = {};
  StreamSubscription<RemoteMessage>? _pushSub;
  StreamSubscription<RemoteMessage>? _openedSub;
  StreamSubscription<Map<String, dynamic>>? _localOpenedSub;
  StreamSubscription<Map<String, dynamic>>? _roomRequestSub;
  StreamSubscription<Map<String, dynamic>>? _liveNotificationSub;
  StreamSubscription<RealtimeStatus>? _realtimeStatusSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final push = ref.read(pushNotificationsProvider);
    final realtime = ref.read(realtimeProvider);
    _pushSub = push.messages.listen(_showPush);
    _openedSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      unawaited(_openFromPush(message.data));
    });
    _localOpenedSub = push.openedPayloads.listen((data) {
      unawaited(_openFromPush(data));
    });
    _roomRequestSub = realtime.roomRequestEvents.listen(_onRoomRequest);
    _liveNotificationSub = realtime.notificationEvents.listen(_onLiveAlert);
    _realtimeStatusSub = realtime.statusChanges.listen((status) {
      if (status == RealtimeStatus.connected &&
          ref.read(sessionProvider).isRegistered) {
        unawaited(ref.read(notificationsProvider.notifier).refresh());
      }
    });
    unawaited(
      push.initialLaunchData().then((data) async {
        if (data == null) return;
        await ref.read(sessionProvider.notifier).restored;
        unawaited(_openFromPush(data));
      }),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      ref.read(appLockProvider.notifier).onAppPaused();
    } else if (state == AppLifecycleState.resumed &&
        ref.read(sessionProvider).isRegistered) {
      if (ref.read(notificationSettingsProvider)) {
        unawaited(ref.read(pushNotificationsProvider).ensureRegistered());
      }
      unawaited(ref.read(notificationsProvider.notifier).refresh());
    }
  }

  bool _markAlertSeen(String key) {
    final now = DateTime.now();
    _seenAlerts.removeWhere((_, ts) => now.difference(ts).inSeconds > 30);
    if (_seenAlerts.containsKey(key)) return false;
    _seenAlerts[key] = now;
    return true;
  }

  void _onRoomRequest(Map<String, dynamic> event) {
    if (!mounted ||
        !ref.read(sessionProvider).isRegistered ||
        !ref.read(notificationSettingsProvider)) {
      return;
    }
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
    if (id != null && id.isNotEmpty) {
      await ref.read(notificationsProvider.notifier).markRead(id);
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
    WidgetsBinding.instance.removeObserver(this);
    _pushSub?.cancel();
    _openedSub?.cancel();
    _localOpenedSub?.cancel();
    _roomRequestSub?.cancel();
    _liveNotificationSub?.cancel();
    _realtimeStatusSub?.cancel();
    super.dispose();
  }

  void _onLiveAlert(Map<String, dynamic> event) {
    if (!mounted ||
        !ref.read(sessionProvider).isRegistered ||
        !ref.read(notificationSettingsProvider)) {
      return;
    }
    unawaited(ref.read(pushNotificationsProvider).showLiveNotification(event));
    final id = event['id'] as String?;
    final type = event['type'] as String? ?? '';
    final payload = asMap(event['payload']) ?? const <String, dynamic>{};
    final requestId = payload['requestId'] as String?;
    if (id != null && !_markAlertSeen('notif:$id')) return;
    if (requestId != null && !_markAlertSeen('req:$requestId')) return;
    final copy = notificationAlertCopy(type, payload);
    _messengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(copy.title),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () => unawaited(
            _openFromPush({
              'notificationId': ?id,
              'type': type,
              ...payload,
            }),
          ),
        ),
      ),
    );
  }

  void _showPush(RemoteMessage message) {
    unawaited(ref.read(notificationsProvider.notifier).refresh());
    if (!ref.read(notificationSettingsProvider)) return;
    final id = message.data['notificationId'] as String?;
    if (id != null && !_markAlertSeen('notif:$id')) return;
    final requestId = message.data['requestId'] as String?;
    if (requestId != null && !_markAlertSeen('req:$requestId')) return;
    final notification = message.notification;
    final copy = notificationAlertCopy(
      message.data['type'] as String? ?? '',
      payloadFromPush(message.data),
    );
    final text = (notification?.title ?? '').trim().isNotEmpty
        ? notification!.title!.trim()
        : copy.title;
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
      builder: (context, child) {
        final locked = ref.watch(appLockProvider.select((s) => s.isLocked));
        return Stack(
          children: [
            ExcludeFocus(
              excluding: locked,
              child: IgnorePointer(
                ignoring: locked,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
            if (locked) const Positioned.fill(child: AppLockOverlay()),
          ],
        );
      },
    );
  }
}
