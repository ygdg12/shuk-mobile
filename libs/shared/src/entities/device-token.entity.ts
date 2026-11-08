import { Column, Entity, Index } from 'typeorm';
import { BaseEntity } from './base.entity';

/**
 * An FCM registration token for one install of the mobile app.
 *
 * A member can be signed in on several devices at once, so this is keyed by
 * the token rather than by the user: the same install re-registering after a
 * token rotation has to update the existing row instead of piling up a new
 * one. Deleted tokens are pruned whenever FCM reports them as unregistered.
 */
@Entity('device_tokens')
@Index(['userId'])
export class DeviceToken extends BaseEntity {
  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ type: 'varchar', length: 512, unique: true })
  token!: string;

  @Column({ type: 'varchar', length: 16, default: 'android' })
  platform!: string;
}
