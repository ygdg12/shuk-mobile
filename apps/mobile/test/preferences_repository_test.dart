import 'package:flutter_test/flutter_test.dart';
import 'package:shuk_mobile/features/preferences/preferences_repository.dart';

void main() {
  group('UserPreferences.fromJson', () {
    test('reads the topics the API sent back after a save', () {
      // This is the exact shape `PUT /preferences/me` replies with. Reading it
      // used to throw a TypeError, which surfaced as "Could not save your
      // interests" even though the save itself had succeeded.
      final prefs = UserPreferences.fromJson(const {
        'topics': ['technology', 'programming', 'gaming', 'science'],
        'onboardingCompleted': true,
        'updatedAt': '2026-10-03T07:22:55.123Z',
      });

      expect(prefs.topics, [
        'technology',
        'programming',
        'gaming',
        'science',
      ]);
      expect(prefs.onboardingCompleted, isTrue);
    });

    test('drops entries that are not usable slugs', () {
      final prefs = UserPreferences.fromJson(const {
        'topics': ['gaming', '', 7, null, 'books'],
      });

      expect(prefs.topics, ['gaming', 'books']);
      expect(prefs.onboardingCompleted, isFalse);
    });

    test('survives a missing or wrongly typed topics field', () {
      expect(UserPreferences.fromJson(const {}).topics, isEmpty);
      expect(
        UserPreferences.fromJson(const {'topics': 'gaming'}).topics,
        isEmpty,
      );
      expect(UserPreferences.fromJson(const {'topics': null}).topics, isEmpty);
    });
  });

  group('InterestTopic.fromJson', () {
    test('reads one catalog entry', () {
      final topic = InterestTopic.fromJson(const {
        'slug': 'technology',
        'label': 'Technology',
        'blurb': 'Gadgets and software',
      });

      expect(topic.slug, 'technology');
      expect(topic.label, 'Technology');
      expect(topic.blurb, 'Gadgets and software');
    });

    test('falls back to empty strings when fields are absent', () {
      final topic = InterestTopic.fromJson(const {});

      expect(topic.slug, isEmpty);
      expect(topic.label, isEmpty);
      expect(topic.blurb, isEmpty);
    });
  });
}