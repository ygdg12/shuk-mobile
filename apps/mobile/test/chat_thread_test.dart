import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shuk_mobile/core/media_upload.dart';
import 'package:shuk_mobile/core/realtime_client.dart';
import 'package:shuk_mobile/core/theme.dart';
import 'package:shuk_mobile/features/auth/session.dart';
import 'package:shuk_mobile/features/chat/chat_controller.dart';
import 'package:shuk_mobile/features/chat/chat_repository.dart';
import 'package:shuk_mobile/features/chat/chat_thread.dart';

/// Memory-backed stand-in for the REST half of chat.
///
/// History is held oldest-first, which is what both the newest page and the
/// `before` page are then sliced out of — the same contract the API honours.
class _FakeChatRepository extends ChatRepository {
  _FakeChatRepository() : super(Dio());

  List<Map<String, dynamic>> rows = const [];
  int pageLoads = 0;
  String? oldestRequestedBefore;
  final sentMessages = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> sendConversationMessage(
    String conversationId,
    String text, {
    String? imageUrl,
  }) async {
    final row = {
      'id': 'sent-${sentMessages.length + 1}',
      'conversationId': conversationId,
      'senderId': 'u1',
      'body': text,
      'imageUrl': imageUrl,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };
    sentMessages.add(row);
    return row;
  }

  @override
  Future<List<Map<String, dynamic>>> conversationMessages(
    String conversationId, {
    int take = 100,
    String? before,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 1));
    pageLoads++;
    if (before == null) return rows.length <= take ? rows : rows.sublist(rows.length - take);

    oldestRequestedBefore = before;
    final cutoff = DateTime.parse(before);
    final older = [
      for (final r in rows)
        if (DateTime.parse(r['createdAt'] as String).isBefore(cutoff)) r,
    ];
    return older.length <= take ? older : older.sublist(older.length - take);
  }

  @override
  Future<List<Map<String, dynamic>>> roomMessages(
    String roomId, {
    int take = 200,
    String? before,
  }) =>
      conversationMessages(roomId, take: take, before: before);
}

/// Sockets that never leave the test: the streams are ours to push into, and
/// every ack is a success without touching a real connection.
class _FakeRealtime extends RealtimeClient {
  final StreamController<Map<String, dynamic>> typingCtl =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> dmCtl =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<void> dmConnectCtl = StreamController<void>.broadcast();
  int markReadCalls = 0;

  @override
  bool get isLive => true;

  @override
  Stream<Map<String, dynamic>> get typingEvents => typingCtl.stream;

  @override
  Stream<Map<String, dynamic>> get dmEvents => dmCtl.stream;

  @override
  Stream<void> get dmConnectEvents => dmConnectCtl.stream;

  @override
  Future<Map<String, dynamic>> joinConversation(String id) async =>
      {'ok': true};

  @override
  Future<void> leaveConversation(String id) async {}

  @override
  Future<Map<String, dynamic>> markConversationRead(String id) async {
    markReadCalls++;
    return {'ok': true};
  }
}

Map<String, dynamic> _row(int index) => {
      'id': 'm$index',
      'senderId': 'u1',
      'body': 'Message $index',
      'createdAt':
          DateTime(2026, 1, 1).add(Duration(minutes: index)).toIso8601String(),
    };

Widget _app({
  required ChatTarget target,
  required _FakeChatRepository repo,
  required _FakeRealtime realtime,
  Map<String, String> names = const {},
  int rows = 4,
}) {
  repo.rows = [for (var i = 0; i < rows; i++) _row(i)];
  return ProviderScope(
    overrides: [
      chatRepositoryProvider.overrideWithValue(repo),
      realtimeProvider.overrideWithValue(realtime),
      currentUserIdProvider.overrideWith((ref) async => 'u1'),
    ],
    child: MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: ChatThreadView(target: target, names: names)),
    ),
  );
}

void main() {
  const target = ChatTarget.dm('c1');

  setUp(() {
    // Both the clipboard and the token store sit behind platform channels that
    // a test host does not implement.
    final messenger = TestDefaultBinaryMessengerBinding.instance
        .defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (_) async {
      return null;
    });
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (_) async => null,
    );
  });

  tearDown(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance
        .defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      null,
    );
  });

  testWidgets('a typing notice from the peer shows, then times out', (
    tester,
  ) async {
    final repo = _FakeChatRepository();
    final realtime = _FakeRealtime();

    await tester.pumpWidget(
      _app(
        target: target,
        repo: repo,
        realtime: realtime,
        names: const {'u2': 'Alice'},
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('Message 3'), findsOneWidget);
    expect(find.textContaining('is typing'), findsNothing);

    realtime.typingCtl.add({
      'conversationId': 'c1',
      'userId': 'u2',
      'isTyping': true,
    });
    await tester.pump();
    expect(find.text('Alice is typing…'), findsOneWidget);

    // The notice is self-expiring: no "stopped typing" event is ever sent.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Alice is typing…'), findsNothing);

    realtime.typingCtl.close();
  });

  testWidgets('scrolling past the oldest message pages in more history', (
    tester,
  ) async {
    final repo = _FakeChatRepository();
    final realtime = _FakeRealtime();

    await tester.pumpWidget(
      _app(target: target, repo: repo, realtime: realtime, rows: 250),
    );
    await tester.pump(const Duration(milliseconds: 20));

    // The newest page only: 150..249, and only what fits on screen is built.
    expect(find.text('Message 249'), findsOneWidget);
    expect(find.text('Message 148'), findsNothing);
    expect(repo.pageLoads, 1);

    // Walk towards the older end until the next page arrives.
    for (var i = 0; i < 60 && repo.pageLoads < 2; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, 400));
      await tester.pump(const Duration(milliseconds: 40));
    }

    expect(repo.pageLoads, 2);
    expect(
      repo.oldestRequestedBefore,
      DateTime(2026, 1, 1).add(const Duration(minutes: 150)).toIso8601String(),
    );
    // The boundary rows now sit just past the viewport after the content
    // grows; keep walking towards the older end until they come on screen.
    // (How far the viewport lands from the boundary depends on bubble and
    // composer sizing, so this is a reachability check, not a fixed offset.)
    for (var i = 0; i < 10 && find.text('Message 148').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, 400));
      await tester.pump(const Duration(milliseconds: 40));
    }
    // The boundary row of the first page is now on screen, with the history
    // folded in above it — and paging did not fire a third time getting there.
    expect(find.text('Message 149'), findsOneWidget);
    expect(find.text('Message 148'), findsOneWidget);
    expect(repo.pageLoads, 2);

    realtime.typingCtl.close();
  });

  testWidgets('long-pressing a message copies its text', (tester) async {
    final copied = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          copied.add(call);
          return null;
        });

    final repo = _FakeChatRepository();
    final realtime = _FakeRealtime();

    await tester.pumpWidget(
      _app(target: target, repo: repo, realtime: realtime),
    );
    await tester.pump(const Duration(milliseconds: 20));

    await tester.longPress(find.text('Message 3'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Copy text'));
    await tester.pumpAndSettle();

    expect(find.text('Message copied'), findsOneWidget);
    final clipboard = copied.firstWhere(
      (call) => call.method == 'Clipboard.setData',
    );
    expect((clipboard.arguments as Map)['text'], 'Message 3');

    realtime.typingCtl.close();
  });

  testWidgets('emoji tray inserts multiple emojis safely and sends message', (
    tester,
  ) async {
    final repo = _FakeChatRepository();
    final realtime = _FakeRealtime();

    await tester.pumpWidget(
      _app(target: target, repo: repo, realtime: realtime),
    );
    await tester.pump(const Duration(milliseconds: 20));

    await tester.tap(find.byTooltip('Add emoji'));
    await tester.pumpAndSettle();

    // Tapping without focusing the input previously threw RangeError (-1).
    await tester.tap(find.text('😀'));
    await tester.pump();
    await tester.tap(find.text('Reactions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🔥'));
    await tester.pump();

    expect(find.text('😀🔥'), findsOneWidget);

    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(repo.sentMessages.length, 1);
    expect(repo.sentMessages.first['body'], '😀🔥');
    expect(find.text('😀🔥'), findsOneWidget);

    realtime.typingCtl.close();
  });

  test('detectImageMime prefers actual magic bytes and normalizes MIME aliases', () {
    final jpegBytes = [0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10];
    final pngBytes = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a];

    expect(
      detectImageMime(jpegBytes, declaredMime: 'image/png', fileName: 'photo.png'),
      'image/jpeg',
    );
    expect(
      detectImageMime(pngBytes, declaredMime: 'image/x-png'),
      'image/png',
    );
    expect(
      detectImageMime([1, 2, 3], declaredMime: 'IMAGE/JPG'),
      'image/jpeg',
    );
  });

  testWidgets('short chat bubbles shrink-wrap content and receiver renders live image', (
    tester,
  ) async {
    final repo = _FakeChatRepository();
    final realtime = _FakeRealtime();
    addTearDown(() {
      realtime.typingCtl.close();
      realtime.dmCtl.close();
      realtime.dmConnectCtl.close();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(repo),
          realtimeProvider.overrideWithValue(realtime),
          currentUserIdProvider.overrideWith((ref) async => 'u1'),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: ChatThreadView(
              target: target,
              names: const {'u2': 'kooky_hamster_252'},
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));

    // Peer sends a short text and an image-only message via socket broadcast.
    realtime.dmCtl.add({
      'id': 'peer-msg-1',
      'conversationId': 'c1',
      'senderId': 'u2',
      'body': 'lii',
      'imageUrl': null,
      'createdAt': DateTime(2026, 1, 2).toIso8601String(),
    });
    await tester.pump();

    expect(find.text('lii'), findsOneWidget);
    // Find the bubble container wrapping 'lii'; on an 800px test viewport it
    // should hug the short text instead of stretching to 0.74 * 800 = 592px.
    final bubbleFinder = find.ancestor(
      of: find.text('lii'),
      matching: find.byWidgetPredicate(
        (w) => w is Container && w.decoration is BoxDecoration,
      ),
    );
    final bubbleSize = tester.getSize(bubbleFinder.first);
    expect(bubbleSize.width, lessThan(180));

    realtime.dmCtl.add({
      'id': 'peer-img-1',
      'conversationId': 'c1',
      'senderId': 'u2',
      'body': '',
      'imageUrl': 'https://res.cloudinary.com/demo/image/upload/chat/sample',
      'createdAt': DateTime(2026, 1, 2, 0, 1).toIso8601String(),
    });
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    final imageSize = tester.getSize(find.byType(Image));
    expect(imageSize.width, greaterThanOrEqualTo(170));
    expect(realtime.markReadCalls, greaterThanOrEqualTo(2));
  });
}
