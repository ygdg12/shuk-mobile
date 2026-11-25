import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shuk_mobile/core/theme.dart';
import 'package:shuk_mobile/features/search/screens/search_screen.dart';
import 'package:shuk_mobile/features/search/search_repository.dart';

class _FakeSearchRepository extends SearchRepository {
  _FakeSearchRepository() : super(Dio());

  Map<String, dynamic>? response;
  String? lastQuery;

  /// Overridable so a test can control completion timing.
  Future<Map<String, dynamic>> Function(String q)? onSearch;

  @override
  Future<Map<String, dynamic>> search(String q) async {
    lastQuery = q;
    final override = onSearch;
    if (override != null) return override(q);
    return response ?? const {'communities': [], 'posts': [], 'comments': []};
  }
}

Widget _app(_FakeSearchRepository repo) {
  return ProviderScope(
    overrides: [searchRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(theme: buildTheme(), home: const SearchScreen()),
  );
}

void main() {
  // Mirrors the real GET /search response envelope.
  final response = {
    'communities': {
      'data': [
        {'id': 'c1', 'name': 'Tech Talk', 'slug': 'tech-talk'},
      ],
      'total': 1,
    },
    'posts': {
      'data': [
        {'id': 'p1', 'title': 'Welcome to Tech Talk', 'communityId': 'c1'},
      ],
      'total': 1,
    },
    'comments': {'data': [], 'total': 0},
  };

  testWidgets('idle state shows no mock topics or popular posts', (
    tester,
  ) async {
    final repo = _FakeSearchRepository();
    await tester.pumpWidget(_app(repo));

    expect(find.text('Search Shuk'), findsOneWidget);
    expect(
      find.text(
        'Type a word or phrase to find posts, communities and comments.',
      ),
      findsOneWidget,
    );
    expect(find.text('Trending Topics 🔥'), findsNothing);
    expect(find.text('Popular Posts'), findsNothing);
    expect(find.text('Let it out...'), findsNothing);
    expect(find.text("You're stronger than you think 💜"), findsNothing);
    expect(repo.lastQuery, isNull);
  });

  testWidgets('submitting the field renders community and post results', (
    tester,
  ) async {
    final repo = _FakeSearchRepository()..response = response;
    await tester.pumpWidget(_app(repo));

    expect(find.text('Search Shuk'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'tech');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(repo.lastQuery, 'tech');
    expect(find.text('Tech Talk'), findsOneWidget);
    expect(find.text('Welcome to Tech Talk'), findsOneWidget);
  });

  testWidgets('typing runs a debounced search without pressing enter', (
    tester,
  ) async {
    final repo = _FakeSearchRepository()..response = response;
    await tester.pumpWidget(_app(repo));

    await tester.enterText(find.byType(TextField), 'tech');
    // Not debounced yet.
    await tester.pump();
    expect(repo.lastQuery, isNull);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(repo.lastQuery, 'tech');
    expect(find.text('Tech Talk'), findsOneWidget);
  });

  testWidgets('the search icon runs the search immediately', (tester) async {
    final repo = _FakeSearchRepository()..response = response;
    await tester.pumpWidget(_app(repo));

    await tester.enterText(find.byType(TextField), 'tech');
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();

    expect(repo.lastQuery, 'tech');
    expect(find.text('Tech Talk'), findsOneWidget);
  });

  testWidgets('clearing the field resets to the idle state', (tester) async {
    final repo = _FakeSearchRepository()..response = response;
    await tester.pumpWidget(_app(repo));

    await tester.enterText(find.byType(TextField), 'tech');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Tech Talk'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();

    expect(find.text('Search Shuk'), findsOneWidget);
    expect(find.text('Tech Talk'), findsNothing);
  });

  testWidgets('a stale response must not overwrite a newer one', (
    tester,
  ) async {
    final repo = _FakeSearchRepository();
    // First request hangs; second resolves immediately with fresh data.
    final first = Completer<Map<String, dynamic>>();
    var call = 0;
    repo.onSearch = (q) {
      call += 1;
      if (call == 1) return first.future;
      return Future.value(response);
    };

    await tester.pumpWidget(_app(repo));

    await tester.enterText(find.byType(TextField), 'tech');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'welcome');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Tech Talk'), findsOneWidget);

    // The stale first request lands late and must be ignored.
    first.complete({
      'communities': {'data': [], 'total': 0},
      'posts': {'data': [], 'total': 0},
      'comments': {'data': [], 'total': 0},
    });
    await tester.pumpAndSettle();

    expect(find.text('Tech Talk'), findsOneWidget);
  });
}
