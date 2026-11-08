import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  Comment,
  Post,
  User,
  UserPreference,
  UserProfile,
  interestTopicLabel,
} from '@shuk/shared';
import { Repository } from 'typeorm';
import { decodeCursor, encodeCursor, CursorPage } from '../common/pagination/cursor';
import { MediaService } from '../media/media.service';
import { PostsService } from '../posts/posts.service';

/** A tag derived from one of the member's chosen interests. */
export interface ProfileTag {
  slug: string;
  label: string;
}

@Injectable()
export class UsersService {
  constructor(
    @InjectRepository(User) private users: Repository<User>,
    @InjectRepository(UserProfile) private profiles: Repository<UserProfile>,
    @InjectRepository(UserPreference)
    private preferences: Repository<UserPreference>,
    @InjectRepository(Post) private posts: Repository<Post>,
    @InjectRepository(Comment) private comments: Repository<Comment>,
    private postsService: PostsService,
    private media: MediaService,
  ) {}

  /**
   * Interest topics rendered as profile tags. They are derived, never stored:
   * the catalog label is looked up from the slug the member already picked, so
   * a reworded label flows through without a migration.
   */
  private async tagsFor(userId: string): Promise<ProfileTag[]> {
    const prefs = await this.preferences.findOne({ where: { userId } });
    return (prefs?.topics ?? [])
      .map((slug) => ({ slug, label: interestTopicLabel(slug) }))
      .filter((t): t is ProfileTag => t.label != null);
  }

  async getByUsername(username: string) {
    const user = await this.users
      .createQueryBuilder('u')
      .where('LOWER(u.username) = LOWER(:username)', { username })
      .getOne();
    if (!user) throw new NotFoundException('User not found');
    const profile = await this.profiles.findOne({ where: { userId: user.id } });
    return {
      id: user.id,
      username: user.username,
      bio: profile?.bio ?? null,
      avatarUrl: profile?.avatarUrl ?? null,
      bannerUrl: profile?.bannerUrl ?? null,
      karmaScore: profile?.karmaScore ?? 0,
      tags: await this.tagsFor(user.id),
      createdAt: user.createdAt,
    };
  }

  async updateProfile(
    userId: string,
    bio?: string,
    avatarUrl?: string,
    bannerUrl?: string,
  ) {
    let profile = await this.profiles.findOne({ where: { userId } });
    if (!profile) {
      profile = this.profiles.create({ userId });
    }
    if (bio !== undefined) profile.bio = bio;
    if (avatarUrl !== undefined) profile.avatarUrl = avatarUrl;
    if (bannerUrl !== undefined) profile.bannerUrl = bannerUrl;
    await this.profiles.save(profile);
    return this.getByUsername((await this.users.findOne({ where: { id: userId } }))!.username!);
  }

  /** Hands the client a presigned PUT for a new profile picture. */
  requestAvatarUpload(mimeType: string, sizeBytes: number) {
    return this.media.requestAvatarUpload(mimeType, sizeBytes);
  }

  /** Hands the client a presigned PUT for a new profile banner. */
  requestBannerUpload(mimeType: string, sizeBytes: number) {
    return this.media.requestBannerUpload(mimeType, sizeBytes);
  }

  /**
   * Redeems an avatar upload: validates and promotes the stored object, then
   * points the profile at its public URL in one step, so a picture can never be
   * "uploaded" without becoming the member's avatar.
   */
  async setAvatar(userId: string, key: string, mimeType: string) {
    const url = await this.media.finalizeAvatar(key, mimeType);
    return this.updateProfile(userId, undefined, url);
  }

  /** Redeems a banner upload, mirroring [setAvatar]. */
  async setBanner(userId: string, key: string, mimeType: string) {
    const url = await this.media.finalizeBanner(key, mimeType);
    return this.updateProfile(userId, undefined, undefined, url);
  }

  async listPosts(userId: string, cursor?: string): Promise<CursorPage<ReturnType<PostsService['toPostDto']>>> {
    const decoded = decodeCursor(cursor);
    const qb = this.posts
      .createQueryBuilder('p')
      .where('p.author_id = :userId', { userId });
    if (decoded) {
      qb.andWhere(
        '(p.created_at < :createdAt OR (p.created_at = :createdAt AND p.id < :id))',
        { createdAt: decoded.createdAt, id: decoded.id },
      );
    }
    qb.orderBy('p.created_at', 'DESC');
    const rows = await qb.take(21).getMany();
    const hasMore = rows.length > 20;
    const data = hasMore ? rows.slice(0, 20) : rows;
    return {
      data: data.map((p) => this.postsService.toPostDto(p)),
      nextCursor:
        hasMore && data.length
          ? encodeCursor(data[data.length - 1].createdAt, data[data.length - 1].id)
          : null,
    };
  }
}
