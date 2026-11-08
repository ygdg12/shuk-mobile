import {
  EngagementRankingStrategy,
  getRankingStrategy,
  NewestFirstRankingStrategy,
} from './ranking.strategy';

/** Records the ordering calls a strategy makes. */
function recorder() {
  const calls: { sort: string; order: string }[] = [];
  return {
    calls,
    orderBy(sort: string, order: 'ASC' | 'DESC') {
      calls.push({ sort, order });
    },
    addOrderBy(sort: string, order: 'ASC' | 'DESC') {
      calls.push({ sort, order });
    },
  };
}

describe('EngagementRankingStrategy', () => {
  it('weights comments above votes', () => {
    const qb = recorder();
    new EngagementRankingStrategy(false).apply(qb);
    expect(qb.calls[0].sort).toContain('vote_score');
    expect(qb.calls[0].sort).toContain('comment_count * 2');
    expect(qb.calls[0].order).toBe('DESC');
  });

  it('is not time ordered, so the feed cannot use a created_at keyset', () => {
    expect(new EngagementRankingStrategy(false).timeOrdered).toBe(false);
  });

  it('decays by age only when decay is enabled', () => {
    const plain = recorder();
    new EngagementRankingStrategy(false).apply(plain);
    const decayed = recorder();
    new EngagementRankingStrategy(true).apply(decayed);

    expect(plain.calls[0].sort).not.toContain('NOW()');
    expect(decayed.calls[0].sort).toContain('POWER');
  });

  it('always tiebreaks on created_at then id, which keyset paging requires', () => {
    for (const decayed of [true, false]) {
      const qb = recorder();
      new EngagementRankingStrategy(decayed).apply(qb);
      expect(qb.calls.slice(1)).toEqual([
        { sort: 'p.created_at', order: 'DESC' },
        { sort: 'p.id', order: 'DESC' },
      ]);
    }
  });
});

describe('NewestFirstRankingStrategy', () => {
  it('orders by created_at then id', () => {
    const qb = recorder();
    new NewestFirstRankingStrategy().apply(qb);
    expect(qb.calls).toEqual([
      { sort: 'p.created_at', order: 'DESC' },
      { sort: 'p.id', order: 'DESC' },
    ]);
  });

  it('is time ordered, so the feed can use an exact keyset cursor', () => {
    expect(new NewestFirstRankingStrategy().timeOrdered).toBe(true);
  });
});

describe('getRankingStrategy', () => {
  const original = process.env.RANKING_TIME_DECAY_ENABLED;

  afterEach(() => {
    if (original === undefined) delete process.env.RANKING_TIME_DECAY_ENABLED;
    else process.env.RANKING_TIME_DECAY_ENABLED = original;
  });

  it('defaults to undecayed engagement ranking', () => {
    delete process.env.RANKING_TIME_DECAY_ENABLED;
    expect(getRankingStrategy()).toBeInstanceOf(EngagementRankingStrategy);
  });

  it('enables decay when the env flag is set', () => {
    process.env.RANKING_TIME_DECAY_ENABLED = 'true';
    const qb = recorder();
    getRankingStrategy().apply(qb);
    expect(qb.calls[0].sort).toContain('POWER');
  });
});
