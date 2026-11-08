import { Column, Entity, Index } from 'typeorm';
import { CommunityVisibility } from '../enums';
import { BaseEntity } from './base.entity';

@Entity('communities')
export class Community extends BaseEntity {
  @Column({ type: 'varchar', length: 80 })
  name!: string;

  @Index({ unique: true })
  @Column({ type: 'varchar', length: 80 })
  slug!: string;

  @Column({ type: 'text', nullable: true })
  description!: string | null;

  @Column({ name: 'icon_url', type: 'varchar', length: 512, nullable: true })
  iconUrl!: string | null;

  @Column({ name: 'banner_url', type: 'varchar', length: 512, nullable: true })
  bannerUrl!: string | null;

  @Column({
    type: 'enum',
    enum: CommunityVisibility,
    default: CommunityVisibility.PUBLIC,
  })
  visibility!: CommunityVisibility;

  @Column({ name: 'nsfw', type: 'boolean', default: false })
  nsfw!: boolean;

  @Column({ name: 'post_approval_required', type: 'boolean', default: false })
  postApprovalRequired!: boolean;

  @Column({ name: 'allowed_post_types', type: 'jsonb', default: () => "'[]'" })
  allowedPostTypes!: string[];

  @Column({ name: 'created_by_id', type: 'uuid' })
  createdById!: string;

  @Column({ name: 'search_vector', type: 'tsvector', nullable: true, select: false })
  searchVector!: string | null;
}

@Entity('community_rules')
export class CommunityRule extends BaseEntity {
  @Column({ name: 'community_id', type: 'uuid' })
  communityId!: string;

  @Column({ type: 'varchar', length: 200 })
  title!: string;

  @Column({ type: 'text' })
  body!: string;

  @Column({ name: 'sort_order', type: 'int', default: 0 })
  sortOrder!: number;
}

@Entity('community_members')
@Index(['communityId', 'userId'], { unique: true })
export class CommunityMember extends BaseEntity {
  @Column({ name: 'community_id', type: 'uuid' })
  communityId!: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ type: 'varchar', length: 20, default: 'member' })
  role!: string;
}

/**
 * A shareable link that lets someone join a community they could not join
 * openly - the only way into a private community. Stored only as a hash, it
 * stays valid until it expires or a moderator revokes it (deletes the row).
 */
@Entity('community_invitations')
@Index(['tokenHash'], { unique: true })
export class CommunityInvitation extends BaseEntity {
  @Column({ name: 'community_id', type: 'uuid' })
  communityId!: string;

  @Column({ name: 'token_hash', type: 'varchar', length: 128 })
  tokenHash!: string;

  @Column({ name: 'created_by_id', type: 'uuid' })
  createdById!: string;

  @Column({ name: 'expires_at', type: 'timestamptz' })
  expiresAt!: Date;
}

@Entity('community_bans')
@Index(['communityId', 'userId'], { unique: true })
export class CommunityBan extends BaseEntity {
  @Column({ name: 'community_id', type: 'uuid' })
  communityId!: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ type: 'text', nullable: true })
  reason!: string | null;

  @Column({ name: 'expires_at', type: 'timestamptz', nullable: true })
  expiresAt!: Date | null;

  @Column({ name: 'banned_by_id', type: 'uuid' })
  bannedById!: string;
}
