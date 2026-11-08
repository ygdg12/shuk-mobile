import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final postsRepositoryProvider = Provider<PostsRepository>((ref) {
  return PostsRepository(ref.watch(dioProvider));
});

class PostsRepository {
  PostsRepository(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> listByCommunity(
    String communityId, {
    String? cursor,
  }) async {
    final res = await _dio.get(
      '/communities/$communityId/posts',
      queryParameters: {if (cursor != null) 'cursor': cursor},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getPost(String id) async {
    final res = await _dio.get('/posts/$id');
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createText({
    required String communityId,
    required String title,
    required String body,
  }) async {
    final res = await _dio.post(
      '/posts',
      data: {
        'communityId': communityId,
        'type': 'text',
        'title': title,
        'body': body,
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createLink({
    required String communityId,
    required String title,
    required String linkUrl,
  }) async {
    final res = await _dio.post(
      '/posts',
      data: {
        'communityId': communityId,
        'type': 'link',
        'title': title,
        'linkUrl': linkUrl,
      },
    );
    return res.data as Map<String, dynamic>;
  }
}
