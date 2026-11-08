"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.NotificationType = exports.AdminRole = exports.PaymentStatus = exports.LoKeyStatus = exports.RoomStatus = exports.ReportStatus = exports.ReportReason = exports.ReportTargetType = exports.VoteValue = exports.VoteTargetType = exports.PostStatus = exports.PostType = exports.CommunityMemberRole = exports.CommunityVisibility = exports.UserStatus = void 0;
var UserStatus;
(function (UserStatus) {
    UserStatus["PENDING_VERIFICATION"] = "pending_verification";
    UserStatus["PENDING_USERNAME"] = "pending_username";
    UserStatus["ACTIVE"] = "active";
    UserStatus["SUSPENDED"] = "suspended";
    UserStatus["BANNED"] = "banned";
})(UserStatus || (exports.UserStatus = UserStatus = {}));
var CommunityVisibility;
(function (CommunityVisibility) {
    CommunityVisibility["PUBLIC"] = "public";
    CommunityVisibility["RESTRICTED"] = "restricted";
    CommunityVisibility["PRIVATE"] = "private";
})(CommunityVisibility || (exports.CommunityVisibility = CommunityVisibility = {}));
var CommunityMemberRole;
(function (CommunityMemberRole) {
    CommunityMemberRole["MEMBER"] = "member";
    CommunityMemberRole["MODERATOR"] = "moderator";
    CommunityMemberRole["LEAD"] = "lead";
})(CommunityMemberRole || (exports.CommunityMemberRole = CommunityMemberRole = {}));
var PostType;
(function (PostType) {
    PostType["TEXT"] = "text";
    PostType["IMAGE"] = "image";
    PostType["VIDEO"] = "video";
    PostType["LINK"] = "link";
    PostType["POLL"] = "poll";
})(PostType || (exports.PostType = PostType = {}));
var PostStatus;
(function (PostStatus) {
    PostStatus["PUBLISHED"] = "published";
    PostStatus["PENDING_APPROVAL"] = "pending_approval";
    PostStatus["REMOVED"] = "removed";
})(PostStatus || (exports.PostStatus = PostStatus = {}));
var VoteTargetType;
(function (VoteTargetType) {
    VoteTargetType["POST"] = "post";
    VoteTargetType["COMMENT"] = "comment";
})(VoteTargetType || (exports.VoteTargetType = VoteTargetType = {}));
var VoteValue;
(function (VoteValue) {
    VoteValue[VoteValue["DOWN"] = -1] = "DOWN";
    VoteValue[VoteValue["UP"] = 1] = "UP";
})(VoteValue || (exports.VoteValue = VoteValue = {}));
var ReportTargetType;
(function (ReportTargetType) {
    ReportTargetType["POST"] = "post";
    ReportTargetType["COMMENT"] = "comment";
    ReportTargetType["USER"] = "user";
    ReportTargetType["ROOM_MESSAGE"] = "room_message";
})(ReportTargetType || (exports.ReportTargetType = ReportTargetType = {}));
var ReportReason;
(function (ReportReason) {
    ReportReason["SPAM"] = "spam";
    ReportReason["HARASSMENT"] = "harassment";
    ReportReason["HATE"] = "hate";
    ReportReason["SEXUAL"] = "sexual";
    ReportReason["VIOLENCE"] = "violence";
    ReportReason["MISINFORMATION"] = "misinformation";
    ReportReason["ILLEGAL"] = "illegal";
    ReportReason["OTHER"] = "other";
})(ReportReason || (exports.ReportReason = ReportReason = {}));
var ReportStatus;
(function (ReportStatus) {
    ReportStatus["OPEN"] = "open";
    ReportStatus["RESOLVED"] = "resolved";
    ReportStatus["ESCALATED"] = "escalated";
})(ReportStatus || (exports.ReportStatus = ReportStatus = {}));
var RoomStatus;
(function (RoomStatus) {
    RoomStatus["PENDING_INVITE"] = "pending_invite";
    RoomStatus["ACTIVE"] = "active";
    RoomStatus["AWAITING_CONTINUE"] = "awaiting_continue";
    RoomStatus["DESTROYED"] = "destroyed";
})(RoomStatus || (exports.RoomStatus = RoomStatus = {}));
var LoKeyStatus;
(function (LoKeyStatus) {
    LoKeyStatus["AVAILABLE"] = "available";
    LoKeyStatus["CONSUMED"] = "consumed";
    LoKeyStatus["REVOKED"] = "revoked";
})(LoKeyStatus || (exports.LoKeyStatus = LoKeyStatus = {}));
var PaymentStatus;
(function (PaymentStatus) {
    PaymentStatus["PENDING"] = "pending";
    PaymentStatus["COMPLETED"] = "completed";
    PaymentStatus["FAILED"] = "failed";
    PaymentStatus["REFUNDED"] = "refunded";
})(PaymentStatus || (exports.PaymentStatus = PaymentStatus = {}));
var AdminRole;
(function (AdminRole) {
    AdminRole["SUPER_ADMIN"] = "super_admin";
    AdminRole["MODERATOR_ADMIN"] = "moderator_admin";
    AdminRole["SUPPORT"] = "support";
})(AdminRole || (exports.AdminRole = AdminRole = {}));
var NotificationType;
(function (NotificationType) {
    NotificationType["COMMENT_REPLY"] = "comment_reply";
    NotificationType["POST_COMMENT"] = "post_comment";
    NotificationType["CONTENT_REMOVED"] = "content_removed";
    NotificationType["BAN_APPLIED"] = "ban_applied";
    NotificationType["ROOM_INVITE"] = "room_invite";
    NotificationType["REPORT_OUTCOME"] = "report_outcome";
})(NotificationType || (exports.NotificationType = NotificationType = {}));
//# sourceMappingURL=index.js.map