import { Column, Entity, Index } from 'typeorm';
import { ReportReason, ReportStatus, ReportTargetType } from '../enums';
import { BaseEntity } from './base.entity';

@Entity('reports')
@Index(['targetType', 'targetId'])
@Index(['reporterId', 'targetType', 'targetId'], { unique: true })
export class Report extends BaseEntity {
  @Column({ name: 'reporter_id', type: 'uuid' })
  reporterId!: string;

  @Column({ name: 'target_type', type: 'enum', enum: ReportTargetType })
  targetType!: ReportTargetType;

  @Column({ name: 'target_id', type: 'uuid' })
  targetId!: string;

  @Column({ type: 'enum', enum: ReportReason })
  reason!: ReportReason;

  @Column({ type: 'text', nullable: true })
  details!: string | null;

  @Column({ type: 'enum', enum: ReportStatus, default: ReportStatus.OPEN })
  status!: ReportStatus;

  @Column({ name: 'community_id', type: 'uuid', nullable: true })
  communityId!: string | null;
}

@Entity('moderation_actions')
@Index(['communityId', 'createdAt'])
export class ModerationAction extends BaseEntity {
  @Column({ name: 'moderator_id', type: 'uuid' })
  moderatorId!: string;

  @Column({ name: 'community_id', type: 'uuid' })
  communityId!: string;

  @Column({ type: 'varchar', length: 64 })
  action!: string;

  @Column({ name: 'target_type', type: 'varchar', length: 32 })
  targetType!: string;

  @Column({ name: 'target_id', type: 'uuid' })
  targetId!: string;

  @Column({ type: 'text', nullable: true })
  reason!: string | null;
}
