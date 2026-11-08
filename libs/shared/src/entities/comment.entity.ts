import { Column, Entity, Index } from 'typeorm';
import { BaseEntity } from './base.entity';

@Entity('comments')
@Index(['postId', 'path'])
export class Comment extends BaseEntity {
  @Column({ name: 'post_id', type: 'uuid' })
  postId!: string;

  @Column({ name: 'author_id', type: 'uuid' })
  authorId!: string;

  @Column({ name: 'parent_id', type: 'uuid', nullable: true })
  parentId!: string | null;

  @Column({ type: 'varchar', length: 2048 })
  path!: string;

  @Column({ type: 'int', default: 0 })
  depth!: number;

  @Column({ type: 'text' })
  body!: string;

  @Column({ name: 'vote_score', type: 'int', default: 0 })
  voteScore!: number;

  @Column({ name: 'edited_at', type: 'timestamptz', nullable: true })
  editedAt!: Date | null;

  @Column({ name: 'deleted_at', type: 'timestamptz', nullable: true })
  deletedAt!: Date | null;

  @Column({ name: 'search_vector', type: 'tsvector', nullable: true, select: false })
  searchVector!: string | null;
}

@Entity('votes')
@Index(['userId', 'targetType', 'targetId'], { unique: true })
export class Vote extends BaseEntity {
  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ name: 'target_type', type: 'varchar', length: 16 })
  targetType!: string;

  @Column({ name: 'target_id', type: 'uuid' })
  targetId!: string;

  @Column({ type: 'smallint' })
  value!: number;
}
