import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/formatting.dart';
import '../../core/media_upload.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(dioProvider));
});

/// Accepts a full invite URL or the bare token it carries.
///
/// The API hands out `.../rooms/join?token=...`; everything from a pasted
/// link to a notification payload reaches this code as one or the other.
String inviteTokenFrom(String raw) {
  final token = Uri.tryParse(raw)?.queryParameters['token'];
  if (token != null && token.isNotEmpty) return token;
  return raw;
}

/// REST half of chat: history, lists and the writes the socket is not the
/// only path for. Every call here has a socket counterpart, which is what
/// lets a screen keep working while the realtime connection is down.
class ChatRepository {
  ChatRepository(this._dio);

  final Dio _dio;

  // ---- rooms -------------------------------------------------------------

  Future<List<Map<String, dynamic>>> listRooms() async {
    final res = await _dio.get('/rooms');
    return asMapList(res.data);
  }

  /// Asks to create a room around [username]; nothing exists until they
  /// approve, so the answer is the pending request rather than a room.
  Future<Map<String, dynamic>> createRoomRequest({
    required String username,
    required String name,
    String? description,
    bool isPrivate = true,
  }) async {
    final res = await _dio.post('/room-requests', data: {
      'username': username,
      'name': name,
      if (description != null && description.isNotEmpty)
        'description': description,
      'isPrivate': isPrivate,
    });
    return asMap(res.data) ?? const {};
  }

  /// Pending requests involving the caller, split by which end they sit on.
  Future<Map<String, dynamic>> listRoomRequests() async {
    final res = await _dio.get('/room-requests');
    return asMap(res.data) ?? const {};
  }

  /// The invitee's approval: the room comes into existence in the answer.
  Future<Map<String, dynamic>> acceptRoomRequest(String requestId) async {
    final res = await _dio.post('/room-requests/$requestId/accept');
    return asMap(res.data) ?? const {};
  }

  Future<void> declineRoomRequest(String requestId) async {
    await _dio.post('/room-requests/$requestId/decline');
  }

  /// Turns an invite link (or a bare token) into membership.
  ///
  /// The API hands out `POST /rooms/join?token=...`; opening it in a browser
  /// would be a GET against a POST-only route, so a client is expected to
  /// replay it with the caller's bearer token — which is what this does.
  Future<Map<String, dynamic>> joinRoom(String token) async {
    final res = await _dio.post('/rooms/join', queryParameters: {'token': token});
    return asMap(res.data) ?? const {};
  }

  /// `before` is the `createdAt` of the oldest row already held; the answer is
  /// the page immediately below it. Omit it for the newest page.
  Future<List<Map<String, dynamic>>> roomMessages(
    String roomId, {
    int take = 200,
    String? before,
  }) async {
    final res = await _dio.get(
      '/rooms/$roomId/messages',
      queryParameters: {
        'take': take,
        'before': ?before,
      },
    );
    return asMapList(res.data);
  }

  Future<String> uploadImage({
    required List<int> bytes,
    required String mimeType,
  }) async {
    final detected = detectImageMime(bytes, declaredMime: mimeType);
    final res = await _dio.post(
      '/media/upload-url',
      data: {'mimeType': detected, 'sizeBytes': bytes.length, 'scope': 'chat'},
    );
    final presign = asMap(res.data) ?? const {};
    await uploadMediaBytes(
      uploadUrl: presign['uploadUrl'] as String,
      bytes: bytes,
      mimeType: detected,
    );
    return presign['publicUrl'] as String;
  }

  Future<Map<String, dynamic>> sendRoomMessage(
    String roomId,
    String text, {
    String? imageUrl,
  }) async {
    final res = await _dio.post(
      '/rooms/$roomId/messages',
      data: {'text': text, 'imageUrl': ?imageUrl},
    );
    return asMap(res.data) ?? const {};
  }

  Future<List<Map<String, dynamic>>> roomMembers(String roomId) async {
    final res = await _dio.get('/rooms/$roomId/members');
    return asMapList(res.data);
  }

  Future<Map<String, dynamic>> inviteToRoom(
    String roomId,
    String username,
  ) async {
    final res = await _dio.post('/rooms/$roomId/invite', data: {
      'username': username,
    });
    return asMap(res.data) ?? const {};
  }

  Future<void> leaveRoom(String roomId) async {
    await _dio.post('/rooms/$roomId/leave');
  }

  Future<void> deleteRoom(String roomId) async {
    await _dio.delete('/rooms/$roomId');
  }

  // ---- direct messages ---------------------------------------------------

  Future<List<Map<String, dynamic>>> listConversations() async {
    final res = await _dio.get('/dms');
    return asMapList(res.data);
  }

  Future<Map<String, dynamic>> startConversation(String username) async {
    final res = await _dio.post('/dms', data: {'username': username});
    return asMap(res.data) ?? const {};
  }

  Future<List<Map<String, dynamic>>> conversationMessages(
    String conversationId, {
    int take = 100,
    String? before,
  }) async {
    final res = await _dio.get(
      '/dms/$conversationId/messages',
      queryParameters: {
        'take': take,
        'before': ?before,
      },
    );
    return asMapList(res.data);
  }

  Future<Map<String, dynamic>> sendConversationMessage(
    String conversationId,
    String text, {
    String? imageUrl,
  }) async {
    final res = await _dio.post(
      '/dms/$conversationId/messages',
      data: {'text': text, 'imageUrl': ?imageUrl},
    );
    return asMap(res.data) ?? const {};
  }

  Future<void> markConversationRead(String conversationId) async {
    await _dio.post('/dms/$conversationId/read');
  }

  /// Rooms count unread from a per-member pointer rather than a per-message
  /// flag, so opening one is what clears it.
  Future<void> markRoomRead(String roomId) async {
    await _dio.post('/rooms/$roomId/read');
  }
}
