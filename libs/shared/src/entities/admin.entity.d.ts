import { AdminRole } from '../enums';
import { BaseEntity } from './base.entity';
export declare class AdminUser extends BaseEntity {
    email: string;
    passwordHash: string;
    role: AdminRole;
    totpSecret: string | null;
    totpEnabled: boolean;
    lastLoginAt: Date | null;
}
export declare class AdminAuditLog extends BaseEntity {
    adminUserId: string;
    action: string;
    targetType: string | null;
    targetId: string | null;
    before: Record<string, unknown> | null;
    after: Record<string, unknown> | null;
    ipAddress: string | null;
}
export declare class PlatformSetting extends BaseEntity {
    key: string;
    value: unknown;
}
export declare class IpBlocklistEntry extends BaseEntity {
    cidr: string;
    reason: string | null;
}
