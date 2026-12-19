import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final votesRepositoryProvider = Provider<VotesRepository>((ref) {
  return VotesRepository(ref.watch(dioProvider));
});

class VotesRepository {
  VotesRepository(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> cast({
    required String postId,
    required int value,
  }) async {
    final res = await _dio.post(
      '/votes',
      data: {
        'targetType': 'post',
        'targetId': postId,
        'value': value,
      },
    );
    return (res.data as Map).cast<String, dynamic>();
  }
}
