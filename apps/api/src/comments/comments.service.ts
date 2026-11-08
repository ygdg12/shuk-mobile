import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Comment, NotificationType, Post, PostStatus, User, UserProfile } from '@shuk/shared';
import { DataSource, In, Repository } from 'typeorm';
import { CursorPage, decodeCursor, encodeCursor } from '../common/pagination/cursor';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class CommentsService {
  constructor(
    @InjectRepository(Comment) private comments: Repository<Comment>,
    @InjectRepository(Post) private posts: Repository<Post>,
    @InjectRepository(User) private users: Repository<User>,
    @InjectRepository(UserProfile) private profiles: Repository<UserProfile>,
    private dataSource: DataSource,
    private notifications: NotificationsService,
  ) {}

  async create(userId: string, postId: string, body: string, parentId?: string) {
    if (!body.trim() || body.length > 10000) {
      throw new BadRequestException('Invalid comment body');
    }
    const post = await this.posts.findOne({ where: { id: postId } });
    if (!post || post.status !== PostStatus.PUBLISHED) {
      throw new NotFoundException('Post not found');
    }

    let parent: Comment | null = null;
    let path: string;
    let depth = 0;
    if (parentId) {
      parent = await this.comments.findOne({ where: { id: parentId, postId } });
      if (!parent || parent.deletedAt) throw new NotFoundException('Parent comment not found');
      depth = parent.depth + 1;
    }

    const dto = await this.dataSource.transaction(async (manager) => {
      const comment = manager.create(Comment, {
        postId,
        authorId: userId,
        parentId: parentId ?? null,
        path: 'pending',
        depth,
        body: body.trim(),
      });
      const saved = await manager.save(comment);
      path = parent ? `${parent.path}.${saved.id}` : saved.id;
      saved.path = path.slice(0, 2048);
      await manager.save(saved);
      await manager.increment(Post, { id: postId }, 'commentCount', 1);
      return { saved, post };
    });

    // The actor is never the recipient here, so one lookup answers both
    // notification shapes below.
    const actorUsername =
      (await this.authorsFor([userId])).get(userId)?.username ?? null;

    if (parent && parent.authorId !== userId) {
      await this.notifications.create(parent.authorId, NotificationType.COMMENT_REPLY, {
        postId,
        commentId: dto.saved.id,
        snippet: body.trim().slice(0, 80),
        actorUsername,
      });
    } else if (!parent && post.authorId !== userId) {
      await this.notifications.create(post.authorId, NotificationType.POST_COMMENT, {
        postId,
        postTitle: post.title,
        snippet: body.trim().slice(0, 80),
        actorUsername,
      });
    }

    return this.toDtoWithAuthor(dto.saved);
  }

  async listByPost(
    postId: string,
    sort: 'top' | 'new' = 'top',
    cursor?: string,
  ): Promise<
    CursorPage<
      ReturnType<CommentsService['toDto']> & {
        authorUsername: string | null;
        authorAvatarUrl: string | null;
      }
    >
  > {
    const decoded = decodeCursor(cursor);
    const qb = this.comments
      .createQueryBuilder('c')
      .where('c.post_id = :postId', { postId })
      .andWhere('c.depth = 0');

    if (decoded) {
      qb.andWhere(
        '(c.created_at < :createdAt OR (c.created_at = :createdAt AND c.id < :id))',
        { createdAt: decoded.createdAt, id: decoded.id },
      );
    }

    if (sort === 'new') {
      qb.orderBy('c.created_at', 'DESC').addOrderBy('c.id', 'DESC');
    } else {
      qb.orderBy('c.vote_score', 'DESC').addOrderBy('c.created_at', 'DESC');
    }

    const roots = await qb.take(21).getMany();
    const hasMore = roots.length > 20;
    const data = hasMore ? roots.slice(0, 20) : roots;

    // Roots and replies travel together, so one lookup covers every byline.
    const threads = await Promise.all(
      data.map(async (root) => ({
        root,
        replies: await this.loadReplies(postId, root.path),
      })),
    );
    const authors = await this.authorsFor(
      threads.flatMap((t) => [t.root, ...t.replies].map((c) => c.authorId)),
    );
    const nameOf = (c: Comment) =>
      c.deletedAt ? null : authors.get(c.authorId)?.username ?? null;
    const avatarOf = (c: Comment) =>
      c.deletedAt ? null : authors.get(c.authorId)?.avatarUrl ?? null;

    return {
      data: threads.map(({ root, replies }) => ({
        ...this.toDto(root),
        authorUsername: nameOf(root),
        authorAvatarUrl: avatarOf(root),
        replies: replies.map((r) => ({
          ...this.toDto(r),
          authorUsername: nameOf(r),
          authorAvatarUrl: avatarOf(r),
        })),
      })),
      nextCursor:
        hasMore && data.length
          ? encodeCursor(data[data.length - 1].createdAt, data[data.length - 1].id)
          : null,
    };
  }

  async update(userId: string, commentId: string, body: string) {
    const comment = await this.comments.findOne({ where: { id: commentId } });
    if (!comment || comment.deletedAt) throw new NotFoundException('Comment not found');
    if (comment.authorId !== userId) throw new ForbiddenException('Not your comment');
    comment.body = body.trim();
    comment.editedAt = new Date();
    await this.comments.save(comment);
    return this.toDtoWithAuthor(comment);
  }

  async remove(userId: string, commentId: string) {
    const comment = await this.comments.findOne({ where: { id: commentId } });
    if (!comment || comment.deletedAt) throw new NotFoundException('Comment not found');
    if (comment.authorId !== userId) throw new ForbiddenException('Not your comment');
    comment.body = '[deleted]';
    comment.deletedAt = new Date();
    await this.comments.save(comment);
    return { deleted: true };
  }

  private async loadReplies(postId: string, rootPath: string): Promise<Comment[]> {
    return this.comments
      .createQueryBuilder('c')
      .where('c.post_id = :postId', { postId })
      .andWhere('c.path LIKE :prefix', { prefix: `${rootPath}.%` })
      .orderBy('c.path', 'ASC')
      .getMany();
  }

  // `authorId -> { username, avatarUrl }` for a batch of comments, so a page of
  // replies costs one extra query rather than one per row.
  private async authorsFor(
    authorIds: string[],
  ): Promise<Map<string, { username: string | null; avatarUrl: string | null }>> {
    const ids = [...new Set(authorIds.filter((id): id is string => !!id))];
    if (!ids.length) return new Map();
    const authors = await this.users.find({
      where: { id: In(ids) },
      relations: { profile: true },
    });
    return new Map(
      authors.map((a) => [
        a.id,
        { username: a.username ?? null, avatarUrl: a.profile?.avatarUrl ?? null },
      ]),
    );
  }

  private async toDtoWithAuthor(c: Comment) {
    const authors = await this.authorsFor([c.authorId]);
    const author = authors.get(c.authorId);
    return {
      ...this.toDto(c),
      authorUsername: c.deletedAt ? null : author?.username ?? null,
      authorAvatarUrl: c.deletedAt ? null : author?.avatarUrl ?? null,
    };
  }

  private toDto(c: Comment) {
    return {
      id: c.id,
      postId: c.postId,
      authorId: c.authorId,
      parentId: c.parentId,
      depth: c.depth,
      body: c.deletedAt ? '[deleted]' : c.body,
      voteScore: c.voteScore,
      editedAt: c.editedAt,
      createdAt: c.createdAt,
    };
  }
}
