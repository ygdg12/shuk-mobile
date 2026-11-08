import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final adsRepositoryProvider = Provider<AdsRepository>((ref) {
  return AdsRepository(ref.watch(dioProvider));
});

/// One promotional slide served by the API and shown in the home carousel.
class AdSlide {
  const AdSlide({
    required this.id,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.linkUrl,
    this.durationSeconds = 4,
  });

  factory AdSlide.fromJson(Map<String, dynamic> json) {
    return AdSlide(
      id: json['id'] as String,
      title: json['title'] as String,
      subtitle: json['subtitle'] as String?,
      imageUrl: json['imageUrl'] as String?,
      linkUrl: json['linkUrl'] as String?,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 4,
    );
  }

  final String id;
  final String title;
  final String? subtitle;
  final String? imageUrl;
  final String? linkUrl;
  final int durationSeconds;
}

class AdsRepository {
  AdsRepository(this._dio);

  final Dio _dio;

  Future<List<AdSlide>> fetch() async {
    final res = await _dio.get('/ads');
    final body = res.data as Map<String, dynamic>;
    final ads = body['ads'] as List<dynamic>? ?? const [];
    return ads
        .map((e) => AdSlide.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}