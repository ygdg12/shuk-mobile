import { BaseEntity } from './base.entity';
import { User } from './user.entity';
export declare class EmailVerification extends BaseEntity {
    userId: string;
    user: User;
    otpHash: string | null;
    tokenHash: string | null;
    expiresAt: Date;
    consumedAt: Date | null;
}
