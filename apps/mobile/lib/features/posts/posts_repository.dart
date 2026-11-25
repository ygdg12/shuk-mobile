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
      queryParameters: {'cursor': ?cursor},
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

  Future<Map<String, dynamic>> requestUpload({
    required String mimeType,
    required int sizeBytes,
  }) async {
    final res = await _dio.post(
      '/media/upload-url',
      data: {'mimeType': mimeType, 'sizeBytes': sizeBytes},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> _createMediaPost({
    required String type,
    required String communityId,
    required String title,
    required List<int> bytes,
    required String mimeType,
  }) async {
    final presign = await requestUpload(
      mimeType: mimeType,
      sizeBytes: bytes.length,
    );
    final uploader = Dio();
    await uploader.put(
      presign['uploadUrl'] as String,
      data: bytes,
      options: Options(headers: {'Content-Type': mimeType}),
    );
    final res = await _dio.post(
      '/posts',
      data: {
        'communityId': communityId,
        'type': type,
        'title': title,
        'media': [
          {'key': presign['key'], 'mimeType': mimeType},
        ],
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createImage({
    required String communityId,
    required String title,
    required List<int> bytes,
    required String mimeType,
  }) {
    return _createMediaPost(
      type: 'image',
      communityId: communityId,
      title: title,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  Future<Map<String, dynamic>> createVideo({
    required String communityId,
    required String title,
    required List<int> bytes,
    required String mimeType,
  }) {
    return _createMediaPost(
      type: 'video',
      communityId: communityId,
      title: title,
      bytes: bytes,
      mimeType: mimeType,
    );
  }
}
