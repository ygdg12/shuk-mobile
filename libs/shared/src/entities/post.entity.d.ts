import { PostStatus, PostType } from '../enums';
import { BaseEntity } from './base.entity';
export declare class Post extends BaseEntity {
    communityId: string;
    authorId: string;
    type: PostType;
    status: PostStatus;
    title: string;
    body: string | null;
    linkUrl: string | null;
    voteScore: number;
    commentCount: number;
    removedAt: Date | null;
    searchVector: string | null;
}
export declare class PostMedia extends BaseEntity {
    postId: string;
    key: string;
    mimeType: string;
    sortOrder: number;
    status: string;
}
