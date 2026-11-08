import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Comment, Community, Post, PostStatus } from '@shuk/shared';
import { Repository } from 'typeorm';

export interface SearchGroup<T> {
  data: T[];
  total: number;
}

@Injectable()
export class SearchService {
  constructor(
    @InjectRepository(Community) private communities: Repository<Community>,
    @InjectRepository(Post) private posts: Repository<Post>,
    @InjectRepository(Comment) private comments: Repository<Comment>,
  ) {}

  async search(q: string, limit = 10) {
    const term = q.trim();
    if (!term) {
      return { communities: { data: [], total: 0 }, posts: { data: [], total: 0 }, comments: { data: [], total: 0 } };
    }

    const communities = await this.communities
      .createQueryBuilder('c')
      .where('c.visibility = :vis', { vis: 'public' })
      .andWhere('(c.name ILIKE :q OR c.description ILIKE :q OR similarity(c.name, :raw) > 0.2)', {
        q: `%${term}%`,
        raw: term,
      })
      .orderBy('similarity(c.name, :raw)', 'DESC')
      .setParameter('raw', term)
      .take(limit)
      .getMany();

    const posts = await this.posts
      .createQueryBuilder('p')
      .where('p.status = :st', { st: PostStatus.PUBLISHED })
      .andWhere('(p.title ILIKE :q OR p.body ILIKE :q)', { q: `%${term}%` })
      .orderBy('p.comment_count', 'DESC')
      .take(limit)
      .getMany();

    const comments = await this.comments
      .createQueryBuilder('c')
      .where('c.deleted_at IS NULL')
      .andWhere('c.body ILIKE :q', { q: `%${term}%` })
      .orderBy('c.created_at', 'DESC')
      .take(limit)
      .getMany();

    return {
      communities: {
        data: communities.map((c) => ({ id: c.id, name: c.name, slug: c.slug })),
        total: communities.length,
      },
      posts: {
        data: posts.map((p) => ({ id: p.id, title: p.title, communityId: p.communityId })),
        total: posts.length,
      },
      comments: {
        data: comments.map((c) => ({
          id: c.id,
          postId: c.postId,
          body: c.body.slice(0, 120),
        })),
        total: comments.length,
      },
    };
  }
}
