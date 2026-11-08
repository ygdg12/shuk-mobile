import { BaseEntity } from './base.entity';
import { User } from './user.entity';
export declare class PasswordReset extends BaseEntity {
    userId: string;
    user: User;
    tokenHash: string;
    expiresAt: Date;
    consumedAt: Date | null;
}
