"use strict";
var __decorate = (this && this.__decorate) || function (decorators, target, key, desc) {
    var c = arguments.length, r = c < 3 ? target : desc === null ? desc = Object.getOwnPropertyDescriptor(target, key) : desc, d;
    if (typeof Reflect === "object" && typeof Reflect.decorate === "function") r = Reflect.decorate(decorators, target, key, desc);
    else for (var i = decorators.length - 1; i >= 0; i--) if (d = decorators[i]) r = (c < 3 ? d(r) : c > 3 ? d(target, key, r) : d(target, key)) || r;
    return c > 3 && r && Object.defineProperty(target, key, r), r;
};
var __metadata = (this && this.__metadata) || function (k, v) {
    if (typeof Reflect === "object" && typeof Reflect.metadata === "function") return Reflect.metadata(k, v);
};
Object.defineProperty(exports, "__esModule", { value: true });
exports.CommunityBan = exports.CommunityMember = exports.CommunityRule = exports.Community = void 0;
const typeorm_1 = require("typeorm");
const enums_1 = require("../enums");
const base_entity_1 = require("./base.entity");
let Community = class Community extends base_entity_1.BaseEntity {
    name;
    slug;
    description;
    iconUrl;
    bannerUrl;
    visibility;
    nsfw;
    postApprovalRequired;
    allowedPostTypes;
    createdById;
    searchVector;
};
exports.Community = Community;
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 80 }),
    __metadata("design:type", String)
], Community.prototype, "name", void 0);
__decorate([
    (0, typeorm_1.Index)({ unique: true }),
    (0, typeorm_1.Column)({ type: 'varchar', length: 80 }),
    __metadata("design:type", String)
], Community.prototype, "slug", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'text', nullable: true }),
    __metadata("design:type", Object)
], Community.prototype, "description", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'icon_url', type: 'varchar', length: 512, nullable: true }),
    __metadata("design:type", Object)
], Community.prototype, "iconUrl", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'banner_url', type: 'varchar', length: 512, nullable: true }),
    __metadata("design:type", Object)
], Community.prototype, "bannerUrl", void 0);
__decorate([
    (0, typeorm_1.Column)({
        type: 'enum',
        enum: enums_1.CommunityVisibility,
        default: enums_1.CommunityVisibility.PUBLIC,
    }),
    __metadata("design:type", String)
], Community.prototype, "visibility", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'nsfw', type: 'boolean', default: false }),
    __metadata("design:type", Boolean)
], Community.prototype, "nsfw", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'post_approval_required', type: 'boolean', default: false }),
    __metadata("design:type", Boolean)
], Community.prototype, "postApprovalRequired", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'allowed_post_types', type: 'jsonb', default: () => "'[]'" }),
    __metadata("design:type", Array)
], Community.prototype, "allowedPostTypes", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'created_by_id', type: 'uuid' }),
    __metadata("design:type", String)
], Community.prototype, "createdById", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'search_vector', type: 'tsvector', nullable: true, select: false }),
    __metadata("design:type", Object)
], Community.prototype, "searchVector", void 0);
exports.Community = Community = __decorate([
    (0, typeorm_1.Entity)('communities')
], Community);
let CommunityRule = class CommunityRule extends base_entity_1.BaseEntity {
    communityId;
    title;
    body;
    sortOrder;
};
exports.CommunityRule = CommunityRule;
__decorate([
    (0, typeorm_1.Column)({ name: 'community_id', type: 'uuid' }),
    __metadata("design:type", String)
], CommunityRule.prototype, "communityId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 200 }),
    __metadata("design:type", String)
], CommunityRule.prototype, "title", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'text' }),
    __metadata("design:type", String)
], CommunityRule.prototype, "body", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'sort_order', type: 'int', default: 0 }),
    __metadata("design:type", Number)
], CommunityRule.prototype, "sortOrder", void 0);
exports.CommunityRule = CommunityRule = __decorate([
    (0, typeorm_1.Entity)('community_rules')
], CommunityRule);
let CommunityMember = class CommunityMember extends base_entity_1.BaseEntity {
    communityId;
    userId;
    role;
};
exports.CommunityMember = CommunityMember;
__decorate([
    (0, typeorm_1.Column)({ name: 'community_id', type: 'uuid' }),
    __metadata("design:type", String)
], CommunityMember.prototype, "communityId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'user_id', type: 'uuid' }),
    __metadata("design:type", String)
], CommunityMember.prototype, "userId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 20, default: 'member' }),
    __metadata("design:type", String)
], CommunityMember.prototype, "role", void 0);
exports.CommunityMember = CommunityMember = __decorate([
    (0, typeorm_1.Entity)('community_members'),
    (0, typeorm_1.Index)(['communityId', 'userId'], { unique: true })
], CommunityMember);
let CommunityBan = class CommunityBan extends base_entity_1.BaseEntity {
    communityId;
    userId;
    reason;
    expiresAt;
    bannedById;
};
exports.CommunityBan = CommunityBan;
__decorate([
    (0, typeorm_1.Column)({ name: 'community_id', type: 'uuid' }),
    __metadata("design:type", String)
], CommunityBan.prototype, "communityId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'user_id', type: 'uuid' }),
    __metadata("design:type", String)
], CommunityBan.prototype, "userId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'text', nullable: true }),
    __metadata("design:type", Object)
], CommunityBan.prototype, "reason", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'expires_at', type: 'timestamptz', nullable: true }),
    __metadata("design:type", Object)
], CommunityBan.prototype, "expiresAt", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'banned_by_id', type: 'uuid' }),
    __metadata("design:type", String)
], CommunityBan.prototype, "bannedById", void 0);
exports.CommunityBan = CommunityBan = __decorate([
    (0, typeorm_1.Entity)('community_bans'),
    (0, typeorm_1.Index)(['communityId', 'userId'], { unique: true })
], CommunityBan);
//# sourceMappingURL=community.entity.js.map