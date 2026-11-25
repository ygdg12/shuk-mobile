import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/push_notifications.dart';
import 'core/realtime_client.dart';
import 'core/theme.dart';
import 'features/auth/session.dart';
import 'router/app_router.dart';

class ShukApp extends ConsumerStatefulWidget {
  const ShukApp({super.key});

  @override
  ConsumerState<ShukApp> createState() => _ShukAppState();
}

class _ShukAppState extends ConsumerState<ShukApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<RemoteMessage>? _pushSub;

  @override
  void initState() {
    super.initState();
    final push = ref.read(pushNotificationsProvider);
    // Watch the sender so a foreground push can be surfaced as a banner: the
    // OS only renders notifications itself while the app is backgrounded.
    _pushSub = push.messages.listen(_showPush);
    // A push tapped while the app was backgrounded opens its own screen.
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _openFromPush(message.data);
    });
    // A push that launched the app from a terminated state. Delayed a tick so
    // the session restore and initial redirect settle first; degrades quietly
    // if the member has signed back out.
    unawaited(
      push.initialMessage().then((message) async {
        if (message == null) return;
        await Future<void>.delayed(const Duration(milliseconds: 400));
        _openFromPush(message.data);
      }),
    );
  }

  void _openFromPush(Map<String, dynamic> data) {
    if (!mounted) return;
    if (!ref.read(sessionProvider).isRegistered) return;
    final route = _routeFromPush(data);
    if (route == null) return;
    ref.read(routerProvider).push(route);
  }

  /// Mirrors the row-tap mapping in notifications_screen.dart. The push payload
  /// only ever carries string ids, so room invites fall back to the room.
  static String? _routeFromPush(Map<String, dynamic> data) {
    final type = data['type'] as String? ?? '';
    switch (type) {
      case 'comment_reply':
      case 'post_comment':
        final postId = data['postId'] as String?;
        return postId == null ? null : '/posts/$postId';
      case 'dm_message':
        final conversationId = data['conversationId'] as String?;
        return conversationId == null ? null : '/chats/dm/$conversationId';
      case 'room_invite':
        final roomId = data['roomId'] as String?;
        return roomId == null ? null : '/chats/room/$roomId';
      default:
        return null;
    }
  }

  @override
  void dispose() {
    _pushSub?.cancel();
    super.dispose();
  }

  void _showPush(RemoteMessage message) {
    final notification = message.notification;
    final text = notification?.title ?? message.data['type'] as String?;
    if (text == null) return;
    _messengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 4)),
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
      theme: buildTheme(palette.isDark ? palette.withBrightness(Brightness.light) : palette),
      darkTheme: buildDarkTheme(palette),
      themeMode: palette.isDark ? ThemeMode.dark : themeMode,
      routerConfig: router,
    );
  }
}
