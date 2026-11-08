import { Column, Entity, JoinColumn, OneToOne } from 'typeorm';
import { BaseEntity } from './base.entity';
import { User } from './user.entity';

/**
 * The interest topics a member picked, plus whether they have been through
 * onboarding. One row per user, created on their first save.
 */
@Entity('user_preferences')
export class UserPreference extends BaseEntity {
  @Column({ name: 'user_id', type: 'uuid', unique: true })
  userId!: string;

  // No inverse side: `User` already pairs one-to-one with `UserProfile`, and a
  // second relation pointing at the same inverse property is ambiguous to
  // TypeORM. The owning side below is all that is needed.
  @OneToOne(() => User, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'user_id' })
  user!: User;

  @Column({ type: 'jsonb', default: () => "'[]'" })
  topics!: string[];

  @Column({ name: 'onboarding_completed_at', type: 'timestamptz', nullable: true })
  onboardingCompletedAt!: Date | null;
}
