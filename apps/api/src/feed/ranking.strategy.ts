/**
 * Feed ordering strategies.
 *
 * Every strategy MUST end with `created_at` and `id` tiebreakers in a fixed
 * direction. Without them two posts that tie on the ranking expression have no
 * stable relative order, so the same row can appear on two consecutive pages or
 * be skipped entirely.
 */

/** The slice of TypeORM's query builder these strategies need. */
export interface OrderableQuery {
  orderBy(sort: string, order: 'ASC' | 'DESC'): void;
  addOrderBy(sort: string, order: 'ASC' | 'DESC'): void;
}

export interface RankingStrategy {
  /**
   * True when ordering is derivable from `created_at`, which lets the feed use
   * an exact keyset cursor instead of an offset.
   */
  readonly timeOrdered: boolean;

  apply(qb: OrderableQuery): void;
}

/**
 * Engagement score, decayed by age so a once-hot post cannot sit at the top of
 * the feed forever.
 *
 * Comments weigh more than votes: replying costs a reader more than upvoting,
 * so it is the stronger signal that the post was worth their attention.
 */
const ENGAGEMENT_DECAY_SQL = (alias: string) =>
  `((${alias}.vote_score + 1) + ${alias}.comment_count * 2) / ` +
  `POWER(EXTRACT(EPOCH FROM (NOW() - ${alias}.created_at)) / 3600 + 2, 1.5)`;

/** Engagement without decay: plain sums, still tiebroken deterministically. */
const ENGAGEMENT_SQL = (alias: string) =>
  `((${alias}.vote_score + 1) + ${alias}.comment_count * 2)`;

export class EngagementRankingStrategy implements RankingStrategy {
  readonly timeOrdered = false;

  constructor(private readonly decayed: boolean) {}

  apply(qb: OrderableQuery): void {
    qb.orderBy(this.decayed ? ENGAGEMENT_DECAY_SQL('p') : ENGAGEMENT_SQL('p'), 'DESC');
    qb.addOrderBy('p.created_at', 'DESC');
    qb.addOrderBy('p.id', 'DESC');
  }
}

/** Plain recency: the only ordering a `(created_at, id)` keyset can page over. */
export class NewestFirstRankingStrategy implements RankingStrategy {
  readonly timeOrdered = true;

  apply(qb: OrderableQuery): void {
    qb.orderBy('p.created_at', 'DESC');
    qb.addOrderBy('p.id', 'DESC');
  }
}

export function getRankingStrategy(): RankingStrategy {
  return new EngagementRankingStrategy(
    process.env.RANKING_TIME_DECAY_ENABLED === 'true',
  );
}
