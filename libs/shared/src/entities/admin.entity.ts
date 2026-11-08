import { Column, Entity, Index } from 'typeorm';
import { AdminRole } from '../enums';
import { BaseEntity } from './base.entity';

@Entity('admin_users')
export class AdminUser extends BaseEntity {
  @Column({ type: 'varchar', length: 255, unique: true })
  email!: string;

  @Column({ name: 'password_hash', type: 'varchar', length: 255 })
  passwordHash!: string;

  @Column({ type: 'enum', enum: AdminRole })
  role!: AdminRole;

  @Column({ name: 'totp_secret', type: 'varchar', length: 128, nullable: true })
  totpSecret!: string | null;

  @Column({ name: 'totp_enabled', type: 'boolean', default: false })
  totpEnabled!: boolean;

  @Column({ name: 'last_login_at', type: 'timestamptz', nullable: true })
  lastLoginAt!: Date | null;
}

@Entity('admin_audit_logs')
@Index(['createdAt'])
export class AdminAuditLog extends BaseEntity {
  @Column({ name: 'admin_user_id', type: 'uuid' })
  adminUserId!: string;

  @Column({ type: 'varchar', length: 64 })
  action!: string;

  @Column({ name: 'target_type', type: 'varchar', length: 64, nullable: true })
  targetType!: string | null;

  @Column({ name: 'target_id', type: 'uuid', nullable: true })
  targetId!: string | null;

  @Column({ type: 'jsonb', nullable: true })
  before!: Record<string, unknown> | null;

  @Column({ type: 'jsonb', nullable: true })
  after!: Record<string, unknown> | null;

  @Column({ name: 'ip_address', type: 'varchar', length: 45, nullable: true })
  ipAddress!: string | null;
}

@Entity('platform_settings')
export class PlatformSetting extends BaseEntity {
  @Column({ type: 'varchar', length: 128, unique: true })
  key!: string;

  @Column({ type: 'jsonb' })
  value!: unknown;
}

@Entity('ip_blocklist')
@Index(['cidr'], { unique: true })
export class IpBlocklistEntry extends BaseEntity {
  @Column({ type: 'varchar', length: 64 })
  cidr!: string;

  @Column({ type: 'text', nullable: true })
  reason!: string | null;
}
