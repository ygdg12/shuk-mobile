import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shuk_mobile/core/formatting.dart';
import 'package:shuk_mobile/core/ui/shuk_avatar.dart';
import 'package:shuk_mobile/features/auth/session.dart';

void main() {
  group('SessionState', () {
    test('visitors and guests are read-only', () {
      const visitor = SessionState.visitor();
      const guest = SessionState(kind: SessionKind.guest);

      expect(visitor.canParticipate, isFalse);
      expect(guest.canParticipate, isFalse);
      expect(visitor.isRegistered, isFalse);
      expect(guest.isRegistered, isFalse);
      expect(guest.isGuest, isTrue);
    });

    test('registered sessions can participate and carry their username', () {
      const session = SessionState(
        kind: SessionKind.registered,
        username: 'happy_tiger_482',
      );

      expect(session.canParticipate, isTrue);
      expect(session.isRegistered, isTrue);
      expect(session.displayName, 'happy_tiger_482');
    });

    test('guests browse under the fixed name "guest"', () {
      const guest = SessionState(kind: SessionKind.guest);
      expect(guest.displayName, 'guest');
    });

    test('a registered session without a stored username still has a name', () {
      const session = SessionState(kind: SessionKind.registered);
      expect(session.displayName, 'you');
    });
  });

  group('compactCount', () {
    test('leaves small numbers alone', () {
      expect(compactCount(0), '0');
      expect(compactCount(999), '999');
    });

    test('abbreviates thousands and millions', () {
      expect(compactCount(1200), '1.2k');
      expect(compactCount(34000), '34k');
      expect(compactCount(1500000), '1.5m');
    });
  });

  group('relativeTime', () {
    String ago(Duration d) =>
        DateTime.now().subtract(d).toUtc().toIso8601String();

    test('handles missing and unparsable input', () {
      expect(relativeTime(null), '');
      expect(relativeTime(''), '');
      expect(relativeTime('not-a-date'), '');
    });

    test('buckets minutes, hours and days', () {
      expect(relativeTime(ago(const Duration(seconds: 20))), 'now');
      expect(relativeTime(ago(const Duration(minutes: 5))), '5m');
      expect(relativeTime(ago(const Duration(hours: 5))), '5h');
      expect(relativeTime(ago(const Duration(days: 2))), '2d');
    });

    test('uses weeks before switching to an absolute date', () {
      expect(relativeTime(ago(const Duration(days: 15))), '2w');
      expect(
        relativeTime(ago(const Duration(days: 90))),
        matches(r'^\d{4}/\d{2}/\d{2}$'),
      );
    });
  });

  testWidgets('ShukAvatar renders the first letter of the username', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: ShukAvatar(username: 'alice')),
    );
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('ShukAvatar falls back to a placeholder with no username', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: ShukAvatar(username: null)),
    );
    expect(find.text('?'), findsOneWidget);
  });
}
