export enum UserStatus {
  PENDING_VERIFICATION = 'pending_verification',
  PENDING_USERNAME = 'pending_username',
  ACTIVE = 'active',
  SUSPENDED = 'suspended',
  BANNED = 'banned',
}

export enum CommunityVisibility {
  PUBLIC = 'public',
  RESTRICTED = 'restricted',
  PRIVATE = 'private',
}

export enum CommunityMemberRole {
  MEMBER = 'member',
  MODERATOR = 'moderator',
  LEAD = 'lead',
}

export enum PostType {
  TEXT = 'text',
  IMAGE = 'image',
  VIDEO = 'video',
  LINK = 'link',
  POLL = 'poll',
}

export enum PostStatus {
  PUBLISHED = 'published',
  PENDING_APPROVAL = 'pending_approval',
  REMOVED = 'removed',
}

export enum VoteTargetType {
  POST = 'post',
  COMMENT = 'comment',
}

export enum VoteValue {
  DOWN = -1,
  UP = 1,
}

export enum ReportTargetType {
  POST = 'post',
  COMMENT = 'comment',
  USER = 'user',
  ROOM_MESSAGE = 'room_message',
}

export enum ReportReason {
  SPAM = 'spam',
  HARASSMENT = 'harassment',
  HATE = 'hate',
  SEXUAL = 'sexual',
  VIOLENCE = 'violence',
  MISINFORMATION = 'misinformation',
  ILLEGAL = 'illegal',
  OTHER = 'other',
}

export enum ReportStatus {
  OPEN = 'open',
  RESOLVED = 'resolved',
  ESCALATED = 'escalated',
}

export enum RoomStatus {
  PENDING_INVITE = 'pending_invite',
  ACTIVE = 'active',
  AWAITING_CONTINUE = 'awaiting_continue',
  DESTROYED = 'destroyed',
}

export enum RoomRequestStatus {
  PENDING = 'pending',
  ACCEPTED = 'accepted',
  DECLINED = 'declined',
}

export enum LoKeyStatus {
  AVAILABLE = 'available',
  CONSUMED = 'consumed',
  REVOKED = 'revoked',
}

export enum PaymentStatus {
  PENDING = 'pending',
  COMPLETED = 'completed',
  FAILED = 'failed',
  REFUNDED = 'refunded',
}

export enum AdminRole {
  SUPER_ADMIN = 'super_admin',
  MODERATOR_ADMIN = 'moderator_admin',
  SUPPORT = 'support',
}

export enum RoomRole {
  OWNER = 'owner',
  MEMBER = 'member',
}

export enum ConversationType {
  DM = 'dm',
}

export enum NotificationType {
  COMMENT_REPLY = 'comment_reply',
  POST_COMMENT = 'post_comment',
  CONTENT_REMOVED = 'content_removed',
  BAN_APPLIED = 'ban_applied',
  ROOM_INVITE = 'room_invite',
  DM_MESSAGE = 'dm_message',
  REPORT_OUTCOME = 'report_outcome',
}
