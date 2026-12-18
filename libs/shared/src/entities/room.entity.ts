import { Column, Entity, Index } from 'typeorm';
import { RoomRole, RoomStatus } from '../enums';
import { BaseEntity } from './base.entity';

@Entity('rooms')
export class Room extends BaseEntity {
  @Column({ name: 'creator_id', type: 'uuid' })
  creatorId!: string;

  @Column({ type: 'varchar', length: 200 })
  name!: string;

  @Column({ type: 'text', nullable: true })
  description!: string | null;

  @Column({ name: 'is_private', type: 'boolean', default: true })
  isPrivate!: boolean;

  @Column({ type: 'enum', enum: RoomStatus, default: RoomStatus.PENDING_INVITE })
  status!: RoomStatus;

  @Column({ name: 'lo_key_id', type: 'uuid', nullable: true })
  loKeyId!: string | null;

  @Column({ name: 'last_activity_at', type: 'timestamptz', default: () => 'now()' })
  lastActivityAt!: Date;

  @Column({ name: 'auto_delete_at', type: 'timestamptz', default: () => 'now() + interval \'1 day\'' })
  autoDeleteAt!: Date;
}

@Entity('room_participants')
@Index(['roomId', 'userId'], { unique: true })
export class RoomParticipant extends BaseEntity {
  @Column({ name: 'room_id', type: 'uuid' })
  roomId!: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ type: 'enum', enum: RoomRole, default: RoomRole.MEMBER })
  role!: RoomRole;

  @Column({ name: 'left_at', type: 'timestamptz', nullable: true })
  leftAt!: Date | null;

  /**
   * When this member last looked at the room. Unread counts are "messages
   * newer than this and not written by me", so a null means the member has
   * never opened it and everything is unread.
   */
  @Column({ name: 'last_read_at', type: 'timestamptz', nullable: true })
  lastReadAt!: Date | null;
}

@Entity('room_invitations')
@Index(['tokenHash'], { unique: true })
export class RoomInvitation extends BaseEntity {
  @Column({ name: 'room_id', type: 'uuid' })
  roomId!: string;

  @Column({ name: 'token_hash', type: 'varchar', length: 128 })
  tokenHash!: string;

  @Column({ name: 'expires_at', type: 'timestamptz' })
  expiresAt!: Date;

  @Column({ name: 'consumed_at', type: 'timestamptz', nullable: true })
  consumedAt!: Date | null;
}

@Entity('messages')
@Index(['roomId', 'createdAt'])
export class Message extends BaseEntity {
  @Column({ name: 'room_id', type: 'uuid' })
  roomId!: string;

  @Column({ name: 'sender_id', type: 'uuid' })
  senderId!: string;

  @Column({ name: 'ciphertext', type: 'text' })
  ciphertext!: string;

  @Column({ name: 'image_url', type: 'varchar', length: 2048, nullable: true })
  imageUrl!: string | null;
}
