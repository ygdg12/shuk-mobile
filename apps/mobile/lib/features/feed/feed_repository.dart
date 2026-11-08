import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final feedRepositoryProvider = Provider<FeedRepository>((ref) {
  return FeedRepository(ref.watch(dioProvider));
});

class FeedRepository {
  FeedRepository(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> fetch({
    required String kind,
    String? cursor,
  }) async {
    final res = await _dio.get(
      '/feed',
      queryParameters: {'kind': kind, if (cursor != null) 'cursor': cursor},
    );
    return res.data as Map<String, dynamic>;
  }
}
