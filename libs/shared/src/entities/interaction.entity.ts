import { Column, Entity, Index } from 'typeorm';
import { BaseEntity } from './base.entity';

@Entity('saved_posts')
@Index(['userId', 'postId'], { unique: true })
export class SavedPost extends BaseEntity {
  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ name: 'post_id', type: 'uuid' })
  postId!: string;
}

@Entity('hidden_posts')
@Index(['userId', 'postId'], { unique: true })
export class HiddenPost extends BaseEntity {
  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ name: 'post_id', type: 'uuid' })
  postId!: string;
}

@Entity('follows')
@Index(['followerId', 'followingId'], { unique: true })
export class Follow extends BaseEntity {
  @Column({ name: 'follower_id', type: 'uuid' })
  followerId!: string;

  @Column({ name: 'following_id', type: 'uuid' })
  followingId!: string;
}

@Entity('blocks')
@Index(['blockerId', 'blockedId'], { unique: true })
export class Block extends BaseEntity {
  @Column({ name: 'blocker_id', type: 'uuid' })
  blockerId!: string;

  @Column({ name: 'blocked_id', type: 'uuid' })
  blockedId!: string;
}
