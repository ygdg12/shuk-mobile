import { UserStatus } from '../enums';
import { BaseEntity } from './base.entity';
import { UserProfile } from './user-profile.entity';
export declare class User extends BaseEntity {
    email: string;
    username: string | null;
    passwordHash: string;
    status: UserStatus;
    emailVerifiedAt: Date | null;
    suspendedUntil: Date | null;
    profile?: UserProfile;
}
