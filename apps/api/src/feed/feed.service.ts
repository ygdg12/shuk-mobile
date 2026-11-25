import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Post, PostStatus } from '@shuk/shared';
import { Repository, SelectQueryBuilder } from 'typeorm';
import {
  CursorPage,
  decodeFeedCursor,
  encodeFeedCursor,
  FeedCursor,
} from '../common/pagination/cursor';
import { PostsService } from '../posts/posts.service';
import { PreferencesService } from '../preferences/preferences.service';
import {
  getRankingStrategy,
  NewestFirstRankingStrategy,
  RankingStrategy,
} from './ranking.strategy';

export type FeedKind = 'home' | 'popular' | 'new';

const PAGE_SIZE = 20;

export type FeedItem = Awaited<ReturnType<PostsService['toFeedDtos']>>[number];

@Injectable()
export class FeedService {
  constructor(
    @InjectRepository(Post) private posts: Repository<Post>,
    private postsService: PostsService,
    private preferences: PreferencesService,
  ) {}

  async getFeed(
    kind: FeedKind,
    userId?: string,
    cursor?: string,
  ): Promise<CursorPage<FeedItem>> {
    const strategy = this.strategyFor(kind);
    const qb = this.posts
      .createQueryBuilder('p')
      .where('p.status = :status', { status: PostStatus.PUBLISHED });

    let communityIds: string[] = [];
    if (kind === 'home' && userId) {
      // Community membership is the primary interest signal, because it is an
      // explicit act. A member who has just picked their topics and joined
      // nothing would otherwise see an empty feed, so the saved topics expand
      // into matching public communities as a fallback.
      communityIds = await this.homeCommunityIds(userId);
      if (communityIds.length) {
        qb.andWhere('p.community_id IN (:...cids)', { cids: communityIds });
      }
      this.excludeHidden(qb, userId);
    }

    const decoded = decodeFeedCursor(cursor);
    let pageResult = await this.page(qb, strategy, decoded);

    // A fresh account may have no memberships, interests that match no public
    // community, or communities with no posts in them. Never leave the home
    // feed empty while published posts exist elsewhere — retry unscoped.
    if (kind === 'home' && userId && communityIds.length && !pageResult.rows.length) {
      const publicQb = this.posts
        .createQueryBuilder('p')
        .where('p.status = :status', { status: PostStatus.PUBLISHED });
      this.excludeHidden(publicQb, userId);
      pageResult = await this.page(publicQb, strategy, decoded);
    }

    const { rows, hasMore, nextOffset } = pageResult;

    const last = rows[rows.length - 1];
    return {
      data: await this.postsService.toFeedDtos(rows, userId),
      nextCursor:
        !hasMore || !last
          ? null
          : encodeFeedCursor(
              strategy.timeOrdered
                ? {
                    mode: 'keyset',
                    createdAt: last.createdAt.toISOString(),
                    id: last.id,
                  }
                : { mode: 'offset', offset: nextOffset },
            ),
    };
  }

  private excludeHidden(qb: SelectQueryBuilder<Post>, userId: string): void {
    // Hidden posts are excluded in SQL. Loading the user's hidden rows and
    // excluding them in JS meant reading the whole table for that user on
    // every single feed request.
    qb.andWhere(
      'NOT EXISTS (SELECT 1 FROM hidden_posts hp WHERE hp.post_id = p.id AND hp.user_id = :userId)',
      { userId },
    );
  }

  /**
   * Which communities the home feed may draw from: the ones the member joined,
   * or — when they have joined nothing — the ones their saved interests point at.
   */
  private async homeCommunityIds(userId: string): Promise<string[]> {
    const joined = await this.preferences.joinedCommunityIds(userId);
    if (joined.length) return joined;
    const { topics } = await this.preferences.getForUser(userId);
    return this.preferences.matchingCommunityIds(topics);
  }

  private strategyFor(kind: FeedKind): RankingStrategy {
    return kind === 'new' ? new NewestFirstRankingStrategy() : getRankingStrategy();
  }

  /**
   * Applies ordering and reads exactly one page, returning one extra row purely
   * to learn whether another page exists.
   *
   * Ranking feeds page by offset: their score is computed from `NOW()` and
   * cannot be reproduced inside a cursor predicate, so a `(created_at, id)`
   * keyset would skip or repeat rows. Time-ordered feeds keep the keyset, which
   * stays exact as new posts arrive above the current page.
   */
  private async page(
    qb: SelectQueryBuilder<Post>,
    strategy: RankingStrategy,
    decoded: FeedCursor | null,
  ): Promise<{ rows: Post[]; hasMore: boolean; nextOffset: number }> {
    const offset = decoded?.mode === 'offset' ? decoded.offset : 0;

    if (strategy.timeOrdered) {
      if (decoded?.mode === 'keyset') {
        qb.andWhere(
          '(p.created_at < :createdAt OR (p.created_at = :createdAt AND p.id < :id))',
          { createdAt: decoded.createdAt, id: decoded.id },
        );
      }
      strategy.apply(qb);
      const fetched = await qb.take(PAGE_SIZE + 1).getMany();
      const hasMore = fetched.length > PAGE_SIZE;
      const rows = hasMore ? fetched.slice(0, PAGE_SIZE) : fetched;
      return { rows, hasMore, nextOffset: offset + rows.length };
    }

    strategy.apply(qb);
    const fetched = await qb.skip(offset).take(PAGE_SIZE + 1).getMany();
    const hasMore = fetched.length > PAGE_SIZE;
    const rows = hasMore ? fetched.slice(0, PAGE_SIZE) : fetched;
    return { rows, hasMore, nextOffset: offset + rows.length };
  }
}
