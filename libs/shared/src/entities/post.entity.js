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
exports.PostMedia = exports.Post = void 0;
const typeorm_1 = require("typeorm");
const enums_1 = require("../enums");
const base_entity_1 = require("./base.entity");
let Post = class Post extends base_entity_1.BaseEntity {
    communityId;
    authorId;
    type;
    status;
    title;
    body;
    linkUrl;
    voteScore;
    commentCount;
    removedAt;
    searchVector;
};
exports.Post = Post;
__decorate([
    (0, typeorm_1.Column)({ name: 'community_id', type: 'uuid' }),
    __metadata("design:type", String)
], Post.prototype, "communityId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'author_id', type: 'uuid' }),
    __metadata("design:type", String)
], Post.prototype, "authorId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'enum', enum: enums_1.PostType }),
    __metadata("design:type", String)
], Post.prototype, "type", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'enum', enum: enums_1.PostStatus, default: enums_1.PostStatus.PUBLISHED }),
    __metadata("design:type", String)
], Post.prototype, "status", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 300 }),
    __metadata("design:type", String)
], Post.prototype, "title", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'text', nullable: true }),
    __metadata("design:type", Object)
], Post.prototype, "body", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'link_url', type: 'varchar', length: 2048, nullable: true }),
    __metadata("design:type", Object)
], Post.prototype, "linkUrl", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'vote_score', type: 'int', default: 0 }),
    __metadata("design:type", Number)
], Post.prototype, "voteScore", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'comment_count', type: 'int', default: 0 }),
    __metadata("design:type", Number)
], Post.prototype, "commentCount", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'removed_at', type: 'timestamptz', nullable: true }),
    __metadata("design:type", Object)
], Post.prototype, "removedAt", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'search_vector', type: 'tsvector', nullable: true, select: false }),
    __metadata("design:type", Object)
], Post.prototype, "searchVector", void 0);
exports.Post = Post = __decorate([
    (0, typeorm_1.Entity)('posts'),
    (0, typeorm_1.Index)(['communityId', 'createdAt']),
    (0, typeorm_1.Index)(['commentCount', 'createdAt'])
], Post);
let PostMedia = class PostMedia extends base_entity_1.BaseEntity {
    postId;
    key;
    mimeType;
    sortOrder;
    status;
};
exports.PostMedia = PostMedia;
__decorate([
    (0, typeorm_1.Column)({ name: 'post_id', type: 'uuid' }),
    __metadata("design:type", String)
], PostMedia.prototype, "postId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 128 }),
    __metadata("design:type", String)
], PostMedia.prototype, "key", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'mime_type', type: 'varchar', length: 128 }),
    __metadata("design:type", String)
], PostMedia.prototype, "mimeType", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'sort_order', type: 'int', default: 0 }),
    __metadata("design:type", Number)
], PostMedia.prototype, "sortOrder", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 32, default: 'quarantine' }),
    __metadata("design:type", String)
], PostMedia.prototype, "status", void 0);
exports.PostMedia = PostMedia = __decorate([
    (0, typeorm_1.Entity)('post_media')
], PostMedia);
//# sourceMappingURL=post.entity.js.map