import { Column, Entity, Index } from 'typeorm';
import { PostStatus, PostType } from '../enums';
import { BaseEntity } from './base.entity';

@Entity('posts')
@Index(['communityId', 'createdAt'])
@Index(['commentCount', 'createdAt'])
export class Post extends BaseEntity {
  @Column({ name: 'community_id', type: 'uuid' })
  communityId!: string;

  @Column({ name: 'author_id', type: 'uuid' })
  authorId!: string;

  @Column({ type: 'enum', enum: PostType })
  type!: PostType;

  @Column({ type: 'enum', enum: PostStatus, default: PostStatus.PUBLISHED })
  status!: PostStatus;

  @Column({ type: 'varchar', length: 300 })
  title!: string;

  @Column({ type: 'text', nullable: true })
  body!: string | null;

  @Column({ name: 'link_url', type: 'varchar', length: 2048, nullable: true })
  linkUrl!: string | null;

  @Column({ name: 'vote_score', type: 'int', default: 0 })
  voteScore!: number;

  @Column({ name: 'comment_count', type: 'int', default: 0 })
  commentCount!: number;

  @Column({ name: 'removed_at', type: 'timestamptz', nullable: true })
  removedAt!: Date | null;

  @Column({ name: 'search_vector', type: 'tsvector', nullable: true, select: false })
  searchVector!: string | null;
}

@Entity('post_media')
export class PostMedia extends BaseEntity {
  @Column({ name: 'post_id', type: 'uuid' })
  postId!: string;

  @Column({ type: 'varchar', length: 128 })
  key!: string;

  @Column({ name: 'mime_type', type: 'varchar', length: 128 })
  mimeType!: string;

  @Column({ name: 'sort_order', type: 'int', default: 0 })
  sortOrder!: number;

  @Column({ type: 'varchar', length: 32, default: 'quarantine' })
  status!: string;
}
