import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final communitiesRepositoryProvider = Provider<CommunitiesRepository>((ref) {
  return CommunitiesRepository(ref.watch(dioProvider));
});

class CommunitiesRepository {
  CommunitiesRepository(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> list({String? cursor}) async {
    final res = await _dio.get(
      '/communities',
      queryParameters: {if (cursor != null) 'cursor': cursor, 'sort': 'new'},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getBySlug(String slug) async {
    final res = await _dio.get('/communities/$slug');
    return res.data as Map<String, dynamic>;
  }

  Future<void> join(String communityId) async {
    await _dio.post('/communities/$communityId/join');
  }

  /// Redeems a community invite token. Public communities can be joined
  /// openly, but a private one can only be entered through this.
  Future<Map<String, dynamic>> joinByToken(String token) async {
    final res = await _dio.post(
      '/communities/join',
      queryParameters: {'token': token},
    );
    return res.data as Map<String, dynamic>;
  }

  /// Mints a fresh invite link. Moderators only - the API rejects anyone else.
  Future<Map<String, dynamic>> createInvite(String communityId) async {
    final res = await _dio.post('/communities/$communityId/invite');
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> create({
    required String name,
    String? description,
    String visibility = 'public',
  }) async {
    final res = await _dio.post(
      '/communities',
      data: {
        'name': name,
        if (description != null) 'description': description,
        'visibility': visibility,
      },
    );
    return res.data as Map<String, dynamic>;
  }
}
