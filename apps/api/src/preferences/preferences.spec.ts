import { BadRequestException } from '@nestjs/common';
import {
  INTEREST_TOPICS,
  MIN_INTEREST_TOPICS,
  interestKeywords,
  isKnownInterestTopic,
  matchesInterestKeyword,
} from '@shuk/shared';
import { Brackets } from 'typeorm';
import type { ObjectLiteral, Repository } from 'typeorm';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { UpdatePreferencesDto } from './dto/preferences.dto';
import { PreferencesService } from './preferences.service';

/** Mirrors the global ValidationPipe config in main.ts. */
async function errorsFor(body: Record<string, unknown>): Promise<string[]> {
  const dto = plainToInstance(UpdatePreferencesDto, body);
  const errors = await validate(dto, {
    whitelist: true,
    forbidNonWhitelisted: true,
  });
  return errors.flatMap((e) => Object.values(e.constraints ?? {}));
}

const SLUG_PATTERN = /^[a-z0-9_]{2,32}$/;

function fakeRepo<T extends ObjectLiteral>(): jest.Mocked<Repository<T>> {
  return {
    findOne: jest.fn(),
    find: jest.fn(),
    create: jest.fn((value) => value),
    save: jest.fn(async (value) => value),
    createQueryBuilder: jest.fn(),
  } as unknown as jest.Mocked<Repository<T>>;
}

function service() {
  const preferences = fakeRepo<any>();
  const communities = fakeRepo<any>();
  const members = fakeRepo<any>();
  const users = fakeRepo<any>();
  users.findOne.mockResolvedValue({ id: 'user-1' } as never);

  const instance = new PreferencesService(
    preferences as unknown as Repository<any>,
    communities as unknown as Repository<any>,
    members as unknown as Repository<any>,
    users as unknown as Repository<any>,
  );
  return { instance, preferences, communities, members, users };
}

describe('interest topic catalog', () => {
  it('publishes unique slugs the preference DTO would accept', () => {
    const slugs = INTEREST_TOPICS.map((t) => t.slug);
    expect(new Set(slugs).size).toBe(slugs.length);
    for (const slug of slugs) {
      expect(slug).toMatch(SLUG_PATTERN);
      expect(isKnownInterestTopic(slug)).toBe(true);
    }
    expect(isKnownInterestTopic('not-a-topic')).toBe(false);
  });

  it('gives every topic searchable keywords and a label', () => {
    for (const topic of INTEREST_TOPICS) {
      expect(topic.keywords.length).toBeGreaterThan(0);
      expect(topic.label.trim()).not.toBe('');
      expect(interestKeywords([topic.slug])).toEqual(
        topic.keywords.map((k) => k.toLowerCase()),
      );
    }
  });

  it('matches community text loosely, as the feed fallback needs', () => {
    const keywords = interestKeywords(['gaming']);
    expect(matchesInterestKeyword('Late Night Gaming', keywords)).toBe(true);
    expect(matchesInterestKeyword('A place for gaming fans', keywords)).toBe(
      true,
    );
    expect(matchesInterestKeyword('Bread baking', keywords)).toBe(false);
    expect(matchesInterestKeyword(null, keywords)).toBe(false);
  });

  it('returns nothing for a selection that is all unknown slugs', () => {
    expect(interestKeywords(['not-a-topic'])).toEqual([]);
  });
});

describe('UpdatePreferencesDto', () => {
  it('accepts the minimum selection', async () => {
    await expect(
      errorsFor({ topics: ['technology', 'gaming', 'music'] }),
    ).resolves.toEqual([]);
  });

  it('requires at least the catalog minimum', async () => {
    const errors = await errorsFor({ topics: ['technology', 'gaming'] });
    expect(errors).toHaveLength(1);
    expect(errors[0]).toContain('topics');
  });

  it('refuses more topics than the catalog offers', async () => {
    const tooMany = Array.from(
      { length: INTEREST_TOPICS.length + 1 },
      (_, i) => `topic_${i}`,
    );
    const errors = await errorsFor({ topics: tooMany });
    expect(errors[0]).toContain('topics');
  });

  it('rejects a slug outside the allowed character set', async () => {
    const errors = await errorsFor({ topics: ['Technology', 'gaming', 'music'] });
    expect(errors).toHaveLength(1);
    expect(errors[0]).toContain('topics');
  });
});

describe('PreferencesService', () => {
  it('reports no onboarding for a member who never saved preferences', async () => {
    const { instance, preferences } = service();
    preferences.findOne.mockResolvedValue(null as never);

    await expect(instance.getForUser('user-1')).resolves.toEqual({
      topics: [],
      onboardingCompleted: false,
      updatedAt: null,
    });
  });

  it('creates the row on first save and marks onboarding complete', async () => {
    const { instance, preferences } = service();
    preferences.findOne.mockResolvedValue(null as never);

    const result = await instance.updateForUser(
      'user-1',
      ['technology', 'gaming'],
      true,
    );

    expect(result.onboardingCompleted).toBe(true);
    expect(result.topics).toEqual(['technology', 'gaming']);
    expect(preferences.save).toHaveBeenCalledTimes(1);
  });

  it('de-duplicates a repeated topic', async () => {
    const { instance, preferences } = service();
    preferences.findOne.mockResolvedValue(null as never);

    const result = await instance.updateForUser(
      'user-1',
      ['gaming', 'gaming', 'music'],
      true,
    );

    expect(result.topics).toEqual(['gaming', 'music']);
  });

  it('leaves a completed onboarding untouched when it is not asked for', async () => {
    const { instance, preferences } = service();
    preferences.findOne.mockResolvedValue({
      topics: ['gaming'],
      onboardingCompletedAt: new Date('2026-01-01T00:00:00Z'),
    } as never);

    const result = await instance.updateForUser(
      'user-1',
      ['gaming', 'music'],
      false,
    );

    expect(result.onboardingCompleted).toBe(true);
  });

  it('rejects a topic that is not in the catalog', async () => {
    const { instance, preferences } = service();
    preferences.findOne.mockResolvedValue(null as never);

    await expect(
      instance.updateForUser('user-1', ['gaming', 'astrology', 'music'], true),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(preferences.save).not.toHaveBeenCalled();
  });

  it('serves the catalog with the minimum the picker must enforce', () => {
    const { instance } = service();
    const catalog = instance.catalog();

    expect(catalog.minSelections).toBe(MIN_INTEREST_TOPICS);
    expect(catalog.data).toHaveLength(INTEREST_TOPICS.length);
    expect(catalog.data[0]).toEqual({
      slug: INTEREST_TOPICS[0].slug,
      label: INTEREST_TOPICS[0].label,
      blurb: INTEREST_TOPICS[0].blurb,
    });
    // Keywords are a server-side matching detail, not part of the public shape.
    expect(catalog.data[0]).not.toHaveProperty('keywords');
  });

  it('lists the communities the member has actually joined', async () => {
    const { instance, members } = service();
    members.find.mockResolvedValue([
      { communityId: 'c1' },
      { communityId: 'c2' },
    ] as never);

    await expect(instance.joinedCommunityIds('user-1')).resolves.toEqual([
      'c1',
      'c2',
    ]);
  });

  it('expands topics into public communities that read as one of them', async () => {
    const { instance, communities } = service();
    const builder = {
      select: jest.fn().mockReturnThis(),
      where: jest.fn().mockReturnThis(),
      andWhere: jest.fn().mockReturnThis(),
      limit: jest.fn().mockReturnThis(),
      getRawMany: jest.fn().mockResolvedValue([{ id: 'c9' }]),
    };
    communities.createQueryBuilder = jest.fn(() => builder) as never;

    await expect(instance.matchingCommunityIds(['gaming'])).resolves.toEqual([
      'c9',
    ]);
    // Only public communities are candidates, and each keyword is bound as a
    // parameter inside a Brackets group rather than interpolated into the SQL.
    expect(builder.where).toHaveBeenCalledWith(
      'c.visibility = :visibility',
      expect.objectContaining({ visibility: 'public' }),
    );
    expect(builder.andWhere).toHaveBeenCalledTimes(1);
    expect(builder.andWhere.mock.calls[0][0]).toBeInstanceOf(Brackets);
  });

  it('does not query communities when the selection has no keywords', async () => {
    const { instance, communities } = service();

    await expect(instance.matchingCommunityIds([])).resolves.toEqual([]);
    expect(communities.createQueryBuilder).not.toHaveBeenCalled();
  });
});
