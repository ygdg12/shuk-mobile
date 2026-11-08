import { CommunityVisibility } from '../enums';
import { BaseEntity } from './base.entity';
export declare class Community extends BaseEntity {
    name: string;
    slug: string;
    description: string | null;
    iconUrl: string | null;
    bannerUrl: string | null;
    visibility: CommunityVisibility;
    nsfw: boolean;
    postApprovalRequired: boolean;
    allowedPostTypes: string[];
    createdById: string;
    searchVector: string | null;
}
export declare class CommunityRule extends BaseEntity {
    communityId: string;
    title: string;
    body: string;
    sortOrder: number;
}
export declare class CommunityMember extends BaseEntity {
    communityId: string;
    userId: string;
    role: string;
}
export declare class CommunityBan extends BaseEntity {
    communityId: string;
    userId: string;
    reason: string | null;
    expiresAt: Date | null;
    bannedById: string;
}
