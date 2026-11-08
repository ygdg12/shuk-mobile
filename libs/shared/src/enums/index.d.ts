export declare enum UserStatus {
    PENDING_VERIFICATION = "pending_verification",
    PENDING_USERNAME = "pending_username",
    ACTIVE = "active",
    SUSPENDED = "suspended",
    BANNED = "banned"
}
export declare enum CommunityVisibility {
    PUBLIC = "public",
    RESTRICTED = "restricted",
    PRIVATE = "private"
}
export declare enum CommunityMemberRole {
    MEMBER = "member",
    MODERATOR = "moderator",
    LEAD = "lead"
}
export declare enum PostType {
    TEXT = "text",
    IMAGE = "image",
    VIDEO = "video",
    LINK = "link",
    POLL = "poll"
}
export declare enum PostStatus {
    PUBLISHED = "published",
    PENDING_APPROVAL = "pending_approval",
    REMOVED = "removed"
}
export declare enum VoteTargetType {
    POST = "post",
    COMMENT = "comment"
}
export declare enum VoteValue {
    DOWN = -1,
    UP = 1
}
export declare enum ReportTargetType {
    POST = "post",
    COMMENT = "comment",
    USER = "user",
    ROOM_MESSAGE = "room_message"
}
export declare enum ReportReason {
    SPAM = "spam",
    HARASSMENT = "harassment",
    HATE = "hate",
    SEXUAL = "sexual",
    VIOLENCE = "violence",
    MISINFORMATION = "misinformation",
    ILLEGAL = "illegal",
    OTHER = "other"
}
export declare enum ReportStatus {
    OPEN = "open",
    RESOLVED = "resolved",
    ESCALATED = "escalated"
}
export declare enum RoomStatus {
    PENDING_INVITE = "pending_invite",
    ACTIVE = "active",
    AWAITING_CONTINUE = "awaiting_continue",
    DESTROYED = "destroyed"
}
export declare enum LoKeyStatus {
    AVAILABLE = "available",
    CONSUMED = "consumed",
    REVOKED = "revoked"
}
export declare enum PaymentStatus {
    PENDING = "pending",
    COMPLETED = "completed",
    FAILED = "failed",
    REFUNDED = "refunded"
}
export declare enum AdminRole {
    SUPER_ADMIN = "super_admin",
    MODERATOR_ADMIN = "moderator_admin",
    SUPPORT = "support"
}
export declare enum NotificationType {
    COMMENT_REPLY = "comment_reply",
    POST_COMMENT = "post_comment",
    CONTENT_REMOVED = "content_removed",
    BAN_APPLIED = "ban_applied",
    ROOM_INVITE = "room_invite",
    REPORT_OUTCOME = "report_outcome"
}
