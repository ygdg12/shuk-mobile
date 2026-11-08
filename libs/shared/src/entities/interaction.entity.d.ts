import { BaseEntity } from './base.entity';
export declare class SavedPost extends BaseEntity {
    userId: string;
    postId: string;
}
export declare class HiddenPost extends BaseEntity {
    userId: string;
    postId: string;
}
export declare class Follow extends BaseEntity {
    followerId: string;
    followingId: string;
}
export declare class Block extends BaseEntity {
    blockerId: string;
    blockedId: string;
}
