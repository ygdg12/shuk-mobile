import { BaseEntity } from './base.entity';
export declare class Poll extends BaseEntity {
    postId: string;
    endsAt: Date;
}
export declare class PollOption extends BaseEntity {
    pollId: string;
    text: string;
    voteCount: number;
    sortOrder: number;
}
export declare class PollVote extends BaseEntity {
    pollId: string;
    pollOptionId: string;
    userId: string;
}
