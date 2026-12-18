import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>((
  ref,
) {
  return NotificationsRepository(ref.watch(dioProvider));
});

class NotificationsRepository {
  NotificationsRepository(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> list({
    String? cursor,
    bool unreadOnly = false,
  }) async {
    final res = await _dio.get(
      '/notifications',
      queryParameters: {
        'cursor': ?cursor,
        if (unreadOnly) 'unreadOnly': 'true',
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<int> unreadCount() async {
    final res = await _dio.get('/notifications/unread-count');
    return (res.data as Map<String, dynamic>)['count'] as int;
  }

  Future<Map<String, dynamic>> get(String id) async {
    final res = await _dio.get('/notifications/${Uri.encodeComponent(id)}');
    return res.data as Map<String, dynamic>;
  }

  Future<void> markRead(String id) async {
    await _dio.patch('/notifications/${Uri.encodeComponent(id)}/read');
  }

  Future<void> markAllRead() async {
    await _dio.post('/notifications/read-all');
  }

  /// Ties this install's FCM token to the signed-in member. Re-registering an
  /// existing token simply moves it to the current account.
  Future<void> registerDevice(String token, String platform) async {
    await _dio.post(
      '/notifications/devices',
      data: {'token': token, 'platform': platform},
    );
  }

  Future<void> removeDevice(String token) async {
    await _dio.delete('/notifications/devices/${Uri.encodeComponent(token)}');
  }
}
