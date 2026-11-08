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
exports.Vote = exports.Comment = void 0;
const typeorm_1 = require("typeorm");
const base_entity_1 = require("./base.entity");
let Comment = class Comment extends base_entity_1.BaseEntity {
    postId;
    authorId;
    parentId;
    path;
    depth;
    body;
    voteScore;
    editedAt;
    deletedAt;
    searchVector;
};
exports.Comment = Comment;
__decorate([
    (0, typeorm_1.Column)({ name: 'post_id', type: 'uuid' }),
    __metadata("design:type", String)
], Comment.prototype, "postId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'author_id', type: 'uuid' }),
    __metadata("design:type", String)
], Comment.prototype, "authorId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'parent_id', type: 'uuid', nullable: true }),
    __metadata("design:type", Object)
], Comment.prototype, "parentId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 2048 }),
    __metadata("design:type", String)
], Comment.prototype, "path", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'int', default: 0 }),
    __metadata("design:type", Number)
], Comment.prototype, "depth", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'text' }),
    __metadata("design:type", String)
], Comment.prototype, "body", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'vote_score', type: 'int', default: 0 }),
    __metadata("design:type", Number)
], Comment.prototype, "voteScore", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'edited_at', type: 'timestamptz', nullable: true }),
    __metadata("design:type", Object)
], Comment.prototype, "editedAt", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'deleted_at', type: 'timestamptz', nullable: true }),
    __metadata("design:type", Object)
], Comment.prototype, "deletedAt", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'search_vector', type: 'tsvector', nullable: true, select: false }),
    __metadata("design:type", Object)
], Comment.prototype, "searchVector", void 0);
exports.Comment = Comment = __decorate([
    (0, typeorm_1.Entity)('comments'),
    (0, typeorm_1.Index)(['postId', 'path'])
], Comment);
let Vote = class Vote extends base_entity_1.BaseEntity {
    userId;
    targetType;
    targetId;
    value;
};
exports.Vote = Vote;
__decorate([
    (0, typeorm_1.Column)({ name: 'user_id', type: 'uuid' }),
    __metadata("design:type", String)
], Vote.prototype, "userId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'target_type', type: 'varchar', length: 16 }),
    __metadata("design:type", String)
], Vote.prototype, "targetType", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'target_id', type: 'uuid' }),
    __metadata("design:type", String)
], Vote.prototype, "targetId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'smallint' }),
    __metadata("design:type", Number)
], Vote.prototype, "value", void 0);
exports.Vote = Vote = __decorate([
    (0, typeorm_1.Entity)('votes'),
    (0, typeorm_1.Index)(['userId', 'targetType', 'targetId'], { unique: true })
], Vote);
//# sourceMappingURL=comment.entity.js.map