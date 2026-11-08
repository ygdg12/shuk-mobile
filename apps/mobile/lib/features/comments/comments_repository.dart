import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final commentsRepositoryProvider = Provider<CommentsRepository>((ref) {
  return CommentsRepository(ref.watch(dioProvider));
});

class CommentsRepository {
  CommentsRepository(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> list(String postId) async {
    final res = await _dio.get('/posts/$postId/comments');
    return res.data as Map<String, dynamic>;
  }

  Future<void> create(String postId, String body, {String? parentId}) async {
    await _dio.post(
      '/posts/$postId/comments',
      data: {'body': body, if (parentId != null) 'parentId': parentId},
    );
  }
}
