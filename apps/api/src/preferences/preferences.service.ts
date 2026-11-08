import { BadRequestException, Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  Community,
  CommunityMember,
  CommunityVisibility,
  INTEREST_TOPICS,
  MIN_INTEREST_TOPICS,
  User,
  UserPreference,
  interestKeywords,
  isKnownInterestTopic,
} from '@shuk/shared';
import { Brackets, Repository } from 'typeorm';

/** Upper bound on communities a single interest expansion may pull in, so a
 * broad selection cannot turn the home feed into the whole platform. */
const MAX_MATCHED_COMMUNITIES = 50;

@Injectable()
export class PreferencesService {
  constructor(
    @InjectRepository(UserPreference)
    private preferences: Repository<UserPreference>,
    @InjectRepository(Community) private communities: Repository<Community>,
    @InjectRepository(CommunityMember)
    private members: Repository<CommunityMember>,
    @InjectRepository(User) private users: Repository<User>,
  ) {}

  /** The picker is driven by this catalog, so clients never invent slugs. */
  catalog() {
    return {
      data: INTEREST_TOPICS.map(({ slug, label, blurb }) => ({
        slug,
        label,
        blurb,
      })),
      minSelections: MIN_INTEREST_TOPICS,
    };
  }

  async getForUser(userId: string) {
    const row = await this.preferences.findOne({ where: { userId } });
    return this.toDto(row);
  }

  async updateForUser(userId: string, topics: string[], completeOnboarding: boolean) {
    const user = await this.users.findOne({ where: { id: userId } });
    if (!user) throw new BadRequestException('Account not found');

    const unknown = topics.filter((slug) => !isKnownInterestTopic(slug));
    if (unknown.length) {
      throw new BadRequestException(`Unknown interest topic(s): ${unknown.join(', ')}`);
    }

    const row =
      (await this.preferences.findOne({ where: { userId } })) ??
      this.preferences.create({
        userId,
        topics: [],
        onboardingCompletedAt: null,
      });

    // De-duplicated so a client that sends the same topic twice cannot inflate
    // the stored set or the keyword list derived from it.
    row.topics = [...new Set(topics)];
    if (completeOnboarding && !row.onboardingCompletedAt) {
      row.onboardingCompletedAt = new Date();
    }

    await this.preferences.save(row);
    return this.toDto(row);
  }

  /**
   * Public communities whose name or description reads as one of the user's
   * topics.
   *
   * Communities carry no topic taxonomy, so this is a keyword match. It is the
   * bridge between "I like gaming" and a home feed that has something in it
   * before the member has joined anything.
   */
  async matchingCommunityIds(topics: readonly string[]): Promise<string[]> {
    const keywords = interestKeywords(topics);
    if (!keywords.length) return [];

    const rows = await this.communities
      .createQueryBuilder('c')
      .select('c.id', 'id')
      .where('c.visibility = :visibility', {
        visibility: CommunityVisibility.PUBLIC,
      })
      .andWhere(
        new Brackets((qb) => {
          keywords.forEach((keyword, i) => {
            const param = `kw${i}`;
            qb.orWhere(`(c.name ILIKE :${param} OR COALESCE(c.description, '') ILIKE :${param})`, {
              [param]: `%${keyword}%`,
            });
          });
        }),
      )
      .limit(MAX_MATCHED_COMMUNITIES)
      .getRawMany<{ id: string }>();

    return rows.map((r) => r.id);
  }

  /** Community ids the member has actually joined. */
  async joinedCommunityIds(userId: string): Promise<string[]> {
    const rows = await this.members.find({
      where: { userId },
      select: { communityId: true },
    });
    return rows.map((r) => r.communityId);
  }

  private toDto(row: UserPreference | null) {
    const topics = row?.topics ?? [];
    return {
      topics,
      onboardingCompleted: row?.onboardingCompletedAt != null,
      updatedAt: row?.updatedAt ?? null,
    };
  }
}
