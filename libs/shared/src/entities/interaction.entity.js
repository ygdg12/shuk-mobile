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
exports.Block = exports.Follow = exports.HiddenPost = exports.SavedPost = void 0;
const typeorm_1 = require("typeorm");
const base_entity_1 = require("./base.entity");
let SavedPost = class SavedPost extends base_entity_1.BaseEntity {
    userId;
    postId;
};
exports.SavedPost = SavedPost;
__decorate([
    (0, typeorm_1.Column)({ name: 'user_id', type: 'uuid' }),
    __metadata("design:type", String)
], SavedPost.prototype, "userId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'post_id', type: 'uuid' }),
    __metadata("design:type", String)
], SavedPost.prototype, "postId", void 0);
exports.SavedPost = SavedPost = __decorate([
    (0, typeorm_1.Entity)('saved_posts'),
    (0, typeorm_1.Index)(['userId', 'postId'], { unique: true })
], SavedPost);
let HiddenPost = class HiddenPost extends base_entity_1.BaseEntity {
    userId;
    postId;
};
exports.HiddenPost = HiddenPost;
__decorate([
    (0, typeorm_1.Column)({ name: 'user_id', type: 'uuid' }),
    __metadata("design:type", String)
], HiddenPost.prototype, "userId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'post_id', type: 'uuid' }),
    __metadata("design:type", String)
], HiddenPost.prototype, "postId", void 0);
exports.HiddenPost = HiddenPost = __decorate([
    (0, typeorm_1.Entity)('hidden_posts'),
    (0, typeorm_1.Index)(['userId', 'postId'], { unique: true })
], HiddenPost);
let Follow = class Follow extends base_entity_1.BaseEntity {
    followerId;
    followingId;
};
exports.Follow = Follow;
__decorate([
    (0, typeorm_1.Column)({ name: 'follower_id', type: 'uuid' }),
    __metadata("design:type", String)
], Follow.prototype, "followerId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'following_id', type: 'uuid' }),
    __metadata("design:type", String)
], Follow.prototype, "followingId", void 0);
exports.Follow = Follow = __decorate([
    (0, typeorm_1.Entity)('follows'),
    (0, typeorm_1.Index)(['followerId', 'followingId'], { unique: true })
], Follow);
let Block = class Block extends base_entity_1.BaseEntity {
    blockerId;
    blockedId;
};
exports.Block = Block;
__decorate([
    (0, typeorm_1.Column)({ name: 'blocker_id', type: 'uuid' }),
    __metadata("design:type", String)
], Block.prototype, "blockerId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'blocked_id', type: 'uuid' }),
    __metadata("design:type", String)
], Block.prototype, "blockedId", void 0);
exports.Block = Block = __decorate([
    (0, typeorm_1.Entity)('blocks'),
    (0, typeorm_1.Index)(['blockerId', 'blockedId'], { unique: true })
], Block);
//# sourceMappingURL=interaction.entity.js.map