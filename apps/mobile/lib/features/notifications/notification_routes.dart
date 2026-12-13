import '../../core/formatting.dart';

String? routeForNotification(String type, Map<String, dynamic> payload) {
  switch (type) {
    case 'comment_reply':
    case 'post_comment':
      final postId = payload['postId'] as String?;
      return postId == null ? null : '/posts/$postId';
    case 'dm_message':
      final conversationId = payload['conversationId'] as String?;
      return conversationId == null ? null : '/chats/dm/$conversationId';
    case 'room_invite':
      final isRoomRequest =
          payload['isRoomRequest'] == true ||
          payload['isRoomRequest'] == 'true' ||
          (payload['requestId'] is String &&
              (payload['requestId'] as String).isNotEmpty);
      if (isRoomRequest) {
        return '/inbox?tab=rooms';
      }
      final link = payload['invitationLink'] as String?;
      final token = link == null
          ? null
          : Uri.tryParse(link)?.queryParameters['token'];
      if (token != null && token.isNotEmpty) {
        return '/rooms/join?token=${Uri.encodeQueryComponent(token)}';
      }
      final roomId = payload['roomId'] as String?;
      return roomId == null ? null : '/chats/room/$roomId';
    default:
      return null;
  }
}

Map<String, dynamic> payloadFromPush(Map<String, dynamic> data) {
  final payload = asMap(data['payload']) ?? <String, dynamic>{};
  for (final key in const [
    'postId',
    'commentId',
    'roomId',
    'conversationId',
    'invitationLink',
    'requestId',
    'isRoomRequest',
    'actorUsername',
    'snippet',
    'postTitle',
    'roomName',
    'reason',
  ]) {
    final value = data[key];
    if (value != null && !payload.containsKey(key)) payload[key] = value;
  }
  return payload;
}
