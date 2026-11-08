import { Column, Entity, Index } from 'typeorm';
import { BaseEntity } from './base.entity';

@Entity('polls')
export class Poll extends BaseEntity {
  @Column({ name: 'post_id', type: 'uuid', unique: true })
  postId!: string;

  @Column({ name: 'ends_at', type: 'timestamptz' })
  endsAt!: Date;
}

@Entity('poll_options')
export class PollOption extends BaseEntity {
  @Column({ name: 'poll_id', type: 'uuid' })
  pollId!: string;

  @Column({ type: 'varchar', length: 200 })
  text!: string;

  @Column({ name: 'vote_count', type: 'int', default: 0 })
  voteCount!: number;

  @Column({ name: 'sort_order', type: 'int', default: 0 })
  sortOrder!: number;
}

@Entity('poll_votes')
@Index(['userId', 'pollId'], { unique: true })
export class PollVote extends BaseEntity {
  @Column({ name: 'poll_id', type: 'uuid' })
  pollId!: string;

  @Column({ name: 'poll_option_id', type: 'uuid' })
  pollOptionId!: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;
}
