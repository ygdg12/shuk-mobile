import { BaseEntity } from './base.entity';
import { User } from './user.entity';
export declare class UserProfile extends BaseEntity {
    userId: string;
    user: User;
    bio: string | null;
    avatarUrl: string | null;
    karmaScore: number;
}
