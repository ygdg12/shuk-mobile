import { BaseEntity } from './base.entity';
export declare class Comment extends BaseEntity {
    postId: string;
    authorId: string;
    parentId: string | null;
    path: string;
    depth: number;
    body: string;
    voteScore: number;
    editedAt: Date | null;
    deletedAt: Date | null;
    searchVector: string | null;
}
export declare class Vote extends BaseEntity {
    userId: string;
    targetType: string;
    targetId: string;
    value: number;
}
