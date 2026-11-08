import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/formatting.dart';

final preferencesRepositoryProvider = Provider<PreferencesRepository>((ref) {
  return PreferencesRepository(ref.watch(dioProvider));
});

/// Mirrors `MIN_INTEREST_TOPICS` in `@shuk/shared`, used only if the catalog
/// request somehow omits it.
const int defaultMinSelections = 3;

/// One interest the member can pick, as the API describes it.
class InterestTopic {
  const InterestTopic({
    required this.slug,
    required this.label,
    required this.blurb,
  });

  final String slug;
  final String label;
  final String blurb;

  factory InterestTopic.fromJson(Map<String, dynamic> json) {
    return InterestTopic(
      slug: json['slug'] as String? ?? '',
      label: json['label'] as String? ?? '',
      blurb: json['blurb'] as String? ?? '',
    );
  }
}

/// The member's saved interests.
class UserPreferences {
  const UserPreferences({required this.topics, required this.onboardingCompleted});

  final List<String> topics;
  final bool onboardingCompleted;

  static const empty = UserPreferences(topics: [], onboardingCompleted: false);

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    final raw = json['topics'];
    return UserPreferences(
      topics: raw is List
          ? raw.whereType<String>().where((t) => t.isNotEmpty).toList()
          : const <String>[],
      onboardingCompleted: json['onboardingCompleted'] == true,
    );
  }
}

/// The catalog plus the server's own minimum, so the client never enforces a
/// different number than `MIN_INTEREST_TOPICS`.
class InterestCatalog {
  const InterestCatalog({required this.topics, required this.minSelections});

  final List<InterestTopic> topics;
  final int minSelections;
}

class PreferencesRepository {
  PreferencesRepository(this._dio);

  final Dio _dio;

  /// The picker is driven entirely by this catalog, so the client never invents
  /// slugs the server would then reject.
  Future<InterestCatalog> catalog() async {
    final res = await _dio.get('/preferences/topics');
    final data = res.data as Map<String, dynamic>;
    return InterestCatalog(
      topics: asMapList(data['data'])
          .map((json) => InterestTopic.fromJson(json))
          .where((t) => t.slug.isNotEmpty)
          .toList(),
      minSelections: asInt(data['minSelections'], defaultMinSelections),
    );
  }

  Future<UserPreferences> me() async {
    final res = await _dio.get('/preferences/me');
    return UserPreferences.fromJson(res.data as Map<String, dynamic>);
  }

  Future<UserPreferences> save(
    List<String> topics, {
    bool completeOnboarding = true,
  }) async {
    final res = await _dio.put(
      '/preferences/me',
      data: {'topics': topics, 'completeOnboarding': completeOnboarding},
    );
    return UserPreferences.fromJson(res.data as Map<String, dynamic>);
  }
}
