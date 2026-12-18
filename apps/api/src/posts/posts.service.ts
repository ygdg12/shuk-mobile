import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  Community,
  Poll,
  PollOption,
  Post,
  PostMedia,
  PostStatus,
  PostType,
  SavedPost,
  User,
  UserProfile,
  Vote,
} from '@shuk/shared';
import { In, Repository } from 'typeorm';
import { CommunitiesService } from '../communities/communities.service';
import { CursorPage, decodeCursor, encodeCursor } from '../common/pagination/cursor';
import { MediaService } from '../media/media.service';
import { CreatePostDto } from './dto/post.dto';

/** Body text is trimmed for feed cards; the full body stays behind the detail view. */
const FEED_BODY_PREVIEW_LIMIT = 240;

@Injectable()
export class PostsService {
  constructor(
    @InjectRepository(Post) private posts: Repository<Post>,
    @InjectRepository(User) private users: Repository<User>,
    @InjectRepository(UserProfile) private profiles: Repository<UserProfile>,
    @InjectRepository(Community) private communities: Repository<Community>,
    @InjectRepository(Poll) private polls: Repository<Poll>,
    @InjectRepository(PollOption) private pollOptions: Repository<PollOption>,
    @InjectRepository(PostMedia) private media: Repository<PostMedia>,
    @InjectRepository(SavedPost) private saved: Repository<SavedPost>,
    @InjectRepository(Vote) private votes: Repository<Vote>,
    private communitiesService: CommunitiesService,
    private mediaService: MediaService,
  ) {}

  async create(userId: string, dto: CreatePostDto) {
    const community = await this.communitiesService.assertCanPost(userId, dto.communityId);

    if (
      community.allowedPostTypes.length > 0 &&
      !community.allowedPostTypes.includes(dto.type)
    ) {
      throw new BadRequestException('Post type not allowed in this community');
    }

    this.validatePayload(dto);

    const status = community.postApprovalRequired
      ? PostStatus.PENDING_APPROVAL
      : PostStatus.PUBLISHED;

    const post = await this.posts.save(
      this.posts.create({
        communityId: dto.communityId,
        authorId: userId,
        type: dto.type,
        status,
        title: dto.title.trim(),
        body: dto.type === PostType.TEXT ? dto.body!.trim() : null,
        linkUrl: dto.type === PostType.LINK ? dto.linkUrl! : null,
      }),
    );

    if (dto.type === PostType.IMAGE || dto.type === PostType.VIDEO) {
      if (!dto.media?.length) throw new BadRequestException('Media required');
      for (let i = 0; i < dto.media.length; i++) {
        await this.mediaService.attachToPost(
          post.id,
          dto.media[i].key,
          dto.media[i].mimeType,
          i,
        );
      }
    }

    if (dto.type === PostType.POLL) {
      const hours = dto.pollDurationHours ?? 24;
      const poll = await this.polls.save(
        this.polls.create({
          postId: post.id,
          endsAt: new Date(Date.now() + hours * 3600 * 1000),
        }),
      );
      await this.pollOptions.save(
        dto.pollOptions!.map((opt, i) =>
          this.pollOptions.create({
            pollId: poll.id,
            text: opt.text.trim(),
            sortOrder: i,
          }),
        ),
      );
    }

    return this.toPostDto(post);
  }

  async findById(id: string, userId?: string) {
    const post = await this.posts.findOne({ where: { id } });
    if (!post || post.status === PostStatus.REMOVED) {
      throw new NotFoundException('Post not found');
    }
    if (post.status === PostStatus.PENDING_APPROVAL) {
      if (!userId || userId !== post.authorId) {
        throw new NotFoundException('Post not found');
      }
    }
    const detail = await this.toPostDetail(post);
    if (post.type === PostType.IMAGE || post.type === PostType.VIDEO) {
      return { ...detail, media: await this.mediaService.listForPost(post.id) };
    }
    if (post.type === PostType.POLL) {
      const poll = await this.polls.findOne({ where: { postId: post.id } });
      const options = poll
        ? await this.pollOptions.find({ where: { pollId: poll.id }, order: { sortOrder: 'ASC' } })
        : [];
      return {
        ...detail,
        poll: poll
          ? {
              endsAt: poll.endsAt,
              options: options.map((o) => ({
                id: o.id,
                text: o.text,
                voteCount: o.voteCount,
              })),
            }
          : null,
      };
    }
    return detail;
  }

  async listByCommunity(
    communityId: string,
    cursor?: string,
  ): Promise<CursorPage<ReturnType<PostsService['toPostDto']>>> {
    const community = await this.communities.findOne({ where: { id: communityId } });
    if (!community) throw new NotFoundException('Community not found');

    const decoded = decodeCursor(cursor);
    const qb = this.posts
      .createQueryBuilder('p')
      .where('p.community_id = :communityId', { communityId })
      .andWhere('p.status = :status', { status: PostStatus.PUBLISHED });

    if (decoded) {
      qb.andWhere(
        '(p.created_at < :createdAt OR (p.created_at = :createdAt AND p.id < :id))',
        { createdAt: decoded.createdAt, id: decoded.id },
      );
    }

    qb.orderBy('p.created_at', 'DESC').addOrderBy('p.id', 'DESC');

    const rows = await qb.take(21).getMany();
    const hasMore = rows.length > 20;
    const data = hasMore ? rows.slice(0, 20) : rows;

    return {
      data: data.map((p) => this.toPostDto(p)),
      nextCursor:
        hasMore && data.length
          ? encodeCursor(data[data.length - 1].createdAt, data[data.length - 1].id)
          : null,
    };
  }

  private validatePayload(dto: CreatePostDto) {
    if (dto.type === PostType.TEXT && !dto.body?.trim()) {
      throw new BadRequestException('Body required for text posts');
    }
    if (dto.type === PostType.LINK && !dto.linkUrl) {
      throw new BadRequestException('Link URL required');
    }
    if ((dto.type === PostType.IMAGE || dto.type === PostType.VIDEO) && !dto.media?.length) {
      throw new BadRequestException('Media required');
    }
    if (dto.type === PostType.POLL) {
      if (!dto.pollOptions || dto.pollOptions.length < 2) {
        throw new BadRequestException('Poll requires 2–6 options');
      }
    }
  }

  private async toPostDetail(post: Post) {
    const author = await this.users.findOne({ where: { id: post.authorId } });
    const authorProfile = await this.profiles.findOne({
      where: { userId: post.authorId },
    });
    const community = await this.communities.findOne({ where: { id: post.communityId } });
    return {
      ...this.toPostDto(post),
      body: post.body,
      linkUrl: post.linkUrl,
      author: author
        ? {
            id: author.id,
            username: author.username,
            avatarUrl: authorProfile?.avatarUrl ?? null,
          }
        : { id: post.authorId, username: null, avatarUrl: null },
      community: community
        ? { id: community.id, name: community.name, slug: community.slug }
        : null,
    };
  }

  toPostDto(post: Post) {
    return {
      id: post.id,
      communityId: post.communityId,
      authorId: post.authorId,
      type: post.type,
      status: post.status,
      title: post.title,
      voteScore: post.voteScore,
      commentCount: post.commentCount,
      createdAt: post.createdAt,
    };
  }

  /**
   * Expands a page of posts into everything a feed card needs to render without
   * a follow-up request per post.
   *
   * Every lookup is batched by id: the previous shape of this data would have
   * cost two `findOne` calls per post (40 queries for a 20-post page). The fixed
   * number of queries here is 1 + posts-with-media, regardless of page size.
   *
   * Per-user state is only present when `userId` is supplied, so an anonymous
   * response carries no misleading `false` that a client might cache and then
   * show to a signed-in user.
   */
  async toFeedDtos(posts: Post[], userId?: string) {
    if (!posts.length) return [];

    const authorIds = [...new Set(posts.map((p) => p.authorId))];
    const communityIds = [...new Set(posts.map((p) => p.communityId))];
    const postIds = posts.map((p) => p.id);
    const mediaPostIds = posts
      .filter((p) => p.type === PostType.IMAGE || p.type === PostType.VIDEO)
      .map((p) => p.id);

    const [authors, communities, mediaRows, savedRows, voteRows] =
      await Promise.all([
        this.users.find({
          where: { id: In(authorIds) },
          relations: { profile: true },
        }),
        this.communities.find({ where: { id: In(communityIds) } }),
        mediaPostIds.length
          ? this.media.find({
              where: { postId: In(mediaPostIds), status: 'published' },
              order: { sortOrder: 'ASC' },
            })
          : Promise.resolve([] as PostMedia[]),
        userId
          ? this.saved.find({ where: { userId, postId: In(postIds) } })
          : Promise.resolve([] as SavedPost[]),
        userId
          ? this.votes.find({
              where: {
                userId,
                targetType: 'post',
                targetId: In(postIds),
              },
            })
          : Promise.resolve([] as Vote[]),
      ]);

    const authorById = new Map(authors.map((a) => [a.id, a]));
    const communityById = new Map(communities.map((c) => [c.id, c]));
    const mediaByPost = new Map<string, PostMedia[]>();
    for (const row of mediaRows) {
      const list = mediaByPost.get(row.postId);
      if (list) list.push(row);
      else mediaByPost.set(row.postId, [row]);
    }
    const savedIds = new Set(savedRows.map((s) => s.postId));
    const voteByPost = new Map(voteRows.map((v) => [v.targetId, v.value]));
    return posts.map((post) => {
      const author = authorById.get(post.authorId);
      const community = communityById.get(post.communityId);
      const cover = mediaByPost.get(post.id)?.[0];

      return {
        ...this.toPostDto(post),
        // A deleted account keeps the post readable instead of blanking the card.
        author: {
          id: post.authorId,
          username: author?.username ?? null,
          avatarUrl: author?.profile?.avatarUrl ?? null,
        },
        community: community
          ? { id: community.id, name: community.name, slug: community.slug }
          : null,
        bodyPreview: post.body
          ? post.body.length > FEED_BODY_PREVIEW_LIMIT
            ? `${post.body.slice(0, FEED_BODY_PREVIEW_LIMIT).trimEnd()}…`
            : post.body
          : null,
        linkUrl: post.linkUrl,
        media: cover
          ? [
              {
                id: cover.id,
                mimeType: cover.mimeType,
                url: this.mediaService.publicUrlForKey(cover.key, cover.mimeType),
              },
            ]
          : [],
        ...(userId
          ? {
              isSaved: savedIds.has(post.id),
              myVote: voteByPost.get(post.id) ?? 0,
            }
          : {}),
      };
    });
  }
}
