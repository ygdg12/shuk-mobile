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
      final requestAccepted =
          payload['roomRequestAccepted'] == true ||
          payload['roomRequestAccepted'] == 'true';
      if (requestAccepted) {
        final acceptedRoomId = payload['roomId'] as String?;
        if (acceptedRoomId != null && acceptedRoomId.isNotEmpty) {
          return '/chats/room/$acceptedRoomId';
        }
      }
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
    'roomRequestAccepted',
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

({String title, String body}) notificationAlertCopy(
  String type,
  Map<String, dynamic> payload,
) {
  final actor = payload['actorUsername'] as String?;
  final who = (actor != null && actor.isNotEmpty) ? 'u/$actor' : 'Someone';
  final snippet = (payload['snippet'] as String? ?? '').trim();
  switch (type) {
    case 'comment_reply':
      return (
        title: '$who replied to your comment',
        body: snippet.isNotEmpty ? snippet : 'Open Shuk to read the reply.',
      );
    case 'post_comment':
      final postTitle = (payload['postTitle'] as String? ?? '').trim();
      final titleText = postTitle.isEmpty ? 'your post' : '"$postTitle"';
      return (
        title: '$who commented on $titleText',
        body: snippet.isNotEmpty ? snippet : 'Tap to view the thread.',
      );
    case 'content_removed':
      return (
        title: payload['commentId'] != null
            ? 'Your comment was removed'
            : 'Your post was removed',
        body: (payload['reason'] as String? ?? '').trim().isNotEmpty
            ? (payload['reason'] as String).trim()
            : 'See notifications for details.',
      );
    case 'ban_applied':
      return (
        title: 'You were banned from a community',
        body: (payload['reason'] as String? ?? '').trim().isNotEmpty
            ? (payload['reason'] as String).trim()
            : 'See notifications for details.',
      );
    case 'room_invite':
      final roomName = (payload['roomName'] as String? ?? '').trim();
      final accepted =
          payload['roomRequestAccepted'] == true ||
          payload['roomRequestAccepted'] == 'true';
      if (accepted) {
        return (
          title: '$who accepted your room request',
          body: roomName.isNotEmpty
              ? 'Room “$roomName” is ready — Tap to open.'
              : 'Your room is ready.',
        );
      }
      final isRoomRequest =
          payload['isRoomRequest'] == true ||
          payload['isRoomRequest'] == 'true' ||
          (payload['requestId'] is String &&
              (payload['requestId'] as String).isNotEmpty);
      if (isRoomRequest) {
        return (
          title: '$who wants to create a room with you',
          body: roomName.isNotEmpty
              ? '“$roomName” — Tap to respond.'
              : 'Tap to respond.',
        );
      }
      return (
        title: 'You were invited to a room',
        body: roomName.isNotEmpty ? 'Join “$roomName”' : 'Tap to join.',
      );
    case 'dm_message':
      return (
        title: actor != null && actor.isNotEmpty
            ? 'New message from $who'
            : 'New direct message',
        body: snippet.isNotEmpty ? snippet : 'Tap to read it.',
      );
    case 'report_outcome':
      return (
        title: 'Your report was resolved',
        body: (payload['reason'] as String? ?? '').trim().isNotEmpty
            ? (payload['reason'] as String).trim()
            : 'Thanks for helping keep Shuk safe.',
      );
    default:
      return (title: 'Shuk', body: 'You have a new notification.');
  }
}
