import { Column, Entity, Index } from 'typeorm';
import { RoomRequestStatus } from '../enums';
import { BaseEntity } from './base.entity';

/**
 * A proposal to create a room around another member. The room itself does not
 * exist until the invitee accepts; declining leaves nothing behind but this
 * resolved row.
 */
@Entity('room_requests')
@Index(['inviteeId', 'status'])
@Index(['requesterId', 'status'])
export class RoomRequest extends BaseEntity {
  @Column({ name: 'requester_id', type: 'uuid' })
  requesterId!: string;

  @Column({ name: 'invitee_id', type: 'uuid' })
  inviteeId!: string;

  @Column({ type: 'varchar', length: 200 })
  name!: string;

  @Column({ type: 'text', nullable: true })
  description!: string | null;

  @Column({ name: 'is_private', type: 'boolean', default: true })
  isPrivate!: boolean;

  /** Paid key the requester offers; spent only once the room comes to exist. */
  @Column({ name: 'lo_key_id', type: 'uuid', nullable: true })
  loKeyId!: string | null;

  @Column({ type: 'enum', enum: RoomRequestStatus, default: RoomRequestStatus.PENDING })
  status!: RoomRequestStatus;

  @Column({ name: 'resolved_at', type: 'timestamptz', nullable: true })
  resolvedAt!: Date | null;
}
