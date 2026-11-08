import { Column, Entity, Index } from 'typeorm';
import { NotificationType } from '../enums';
import { BaseEntity } from './base.entity';

@Entity('notifications')
@Index(['userId', 'createdAt'])
export class Notification extends BaseEntity {
  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ type: 'enum', enum: NotificationType })
  type!: NotificationType;

  @Column({ type: 'jsonb' })
  payload!: Record<string, unknown>;

  @Column({ name: 'read_at', type: 'timestamptz', nullable: true })
  readAt!: Date | null;
}

@Entity('notification_settings')
@Index(['userId', 'type'], { unique: true })
export class NotificationSetting extends BaseEntity {
  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ type: 'varchar', length: 64 })
  type!: string;

  @Column({ type: 'boolean', default: true })
  enabled!: boolean;
}
