import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final usersRepositoryProvider = Provider<UsersRepository>((ref) {
  return UsersRepository(ref.watch(dioProvider));
});

class UsersRepository {
  UsersRepository(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> me() async {
    final res = await _dio.get('/users/me');
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> profile(String username) async {
    final res = await _dio.get('/users/$username');
    return res.data as Map<String, dynamic>;
  }

  /// Updates the signed-in member's bio and/or profile images. Only the fields
  /// that are non-null are sent, so one editor can save a bio without
  /// disturbing a picture it never touched.
  Future<Map<String, dynamic>> updateMe({
    String? bio,
    String? avatarUrl,
    String? bannerUrl,
  }) async {
    final res = await _dio.patch(
      '/users/me',
      data: {
        if (bio != null) 'bio': bio,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
        if (bannerUrl != null) 'bannerUrl': bannerUrl,
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> requestAvatarUpload({
    required String mimeType,
    required int sizeBytes,
  }) async {
    final res = await _dio.post(
      '/users/me/avatar/upload-url',
      data: {'mimeType': mimeType, 'sizeBytes': sizeBytes},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> setAvatar({
    required String key,
    required String mimeType,
  }) async {
    final res = await _dio.post(
      '/users/me/avatar',
      data: {'key': key, 'mimeType': mimeType},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> requestBannerUpload({
    required String mimeType,
    required int sizeBytes,
  }) async {
    final res = await _dio.post(
      '/users/me/banner/upload-url',
      data: {'mimeType': mimeType, 'sizeBytes': sizeBytes},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> setBanner({
    required String key,
    required String mimeType,
  }) async {
    final res = await _dio.post(
      '/users/me/banner',
      data: {'key': key, 'mimeType': mimeType},
    );
    return res.data as Map<String, dynamic>;
  }

  /// Uploads [bytes] straight to object storage through a presigned URL, then
  /// asks the API to promote it to the member's avatar. Returns the updated
  /// profile so the caller can refresh without a second round trip.
  Future<Map<String, dynamic>> uploadAvatar({
    required List<int> bytes,
    required String mimeType,
  }) {
    return _uploadImage(
      bytes: bytes,
      mimeType: mimeType,
      request: requestAvatarUpload,
      commit: setAvatar,
    );
  }

  /// Banner counterpart of [uploadAvatar].
  Future<Map<String, dynamic>> uploadBanner({
    required List<int> bytes,
    required String mimeType,
  }) {
    return _uploadImage(
      bytes: bytes,
      mimeType: mimeType,
      request: requestBannerUpload,
      commit: setBanner,
    );
  }

  Future<Map<String, dynamic>> _uploadImage({
    required List<int> bytes,
    required String mimeType,
    required Future<Map<String, dynamic>> Function({
      required String mimeType,
      required int sizeBytes,
    }) request,
    required Future<Map<String, dynamic>> Function({
      required String key,
      required String mimeType,
    }) commit,
  }) async {
    final presign = await request(mimeType: mimeType, sizeBytes: bytes.length);
    // A dedicated client, not the authenticated one: the presigned URL already
    // carries its own credentials and points at storage, not the API.
    final uploader = Dio();
    await uploader.put(
      presign['uploadUrl'] as String,
      data: bytes,
      options: Options(headers: {'Content-Type': mimeType}),
    );
    return commit(key: presign['key'] as String, mimeType: mimeType);
  }
}
