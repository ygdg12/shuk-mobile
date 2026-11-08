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
exports.PollVote = exports.PollOption = exports.Poll = void 0;
const typeorm_1 = require("typeorm");
const base_entity_1 = require("./base.entity");
let Poll = class Poll extends base_entity_1.BaseEntity {
    postId;
    endsAt;
};
exports.Poll = Poll;
__decorate([
    (0, typeorm_1.Column)({ name: 'post_id', type: 'uuid', unique: true }),
    __metadata("design:type", String)
], Poll.prototype, "postId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'ends_at', type: 'timestamptz' }),
    __metadata("design:type", Date)
], Poll.prototype, "endsAt", void 0);
exports.Poll = Poll = __decorate([
    (0, typeorm_1.Entity)('polls')
], Poll);
let PollOption = class PollOption extends base_entity_1.BaseEntity {
    pollId;
    text;
    voteCount;
    sortOrder;
};
exports.PollOption = PollOption;
__decorate([
    (0, typeorm_1.Column)({ name: 'poll_id', type: 'uuid' }),
    __metadata("design:type", String)
], PollOption.prototype, "pollId", void 0);
__decorate([
    (0, typeorm_1.Column)({ type: 'varchar', length: 200 }),
    __metadata("design:type", String)
], PollOption.prototype, "text", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'vote_count', type: 'int', default: 0 }),
    __metadata("design:type", Number)
], PollOption.prototype, "voteCount", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'sort_order', type: 'int', default: 0 }),
    __metadata("design:type", Number)
], PollOption.prototype, "sortOrder", void 0);
exports.PollOption = PollOption = __decorate([
    (0, typeorm_1.Entity)('poll_options')
], PollOption);
let PollVote = class PollVote extends base_entity_1.BaseEntity {
    pollId;
    pollOptionId;
    userId;
};
exports.PollVote = PollVote;
__decorate([
    (0, typeorm_1.Column)({ name: 'poll_id', type: 'uuid' }),
    __metadata("design:type", String)
], PollVote.prototype, "pollId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'poll_option_id', type: 'uuid' }),
    __metadata("design:type", String)
], PollVote.prototype, "pollOptionId", void 0);
__decorate([
    (0, typeorm_1.Column)({ name: 'user_id', type: 'uuid' }),
    __metadata("design:type", String)
], PollVote.prototype, "userId", void 0);
exports.PollVote = PollVote = __decorate([
    (0, typeorm_1.Entity)('poll_votes'),
    (0, typeorm_1.Index)(['userId', 'pollId'], { unique: true })
], PollVote);
//# sourceMappingURL=poll.entity.js.map