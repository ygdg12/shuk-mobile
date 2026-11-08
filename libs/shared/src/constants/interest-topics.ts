/**
 * The interest catalog a new member picks from at signup.
 *
 * Slugs are the wire format: they are what `user_preferences.topics` stores, so
 * they must stay stable even when a label or blurb is reworded. `keywords` drive
 * the loose community matching used to seed a personalised feed — communities
 * carry no topic taxonomy of their own, so a keyword hit on a name or
 * description is the only signal available.
 */
export interface InterestTopic {
  slug: string;
  label: string;
  blurb: string;
  keywords: string[];
}

export const INTEREST_TOPICS: readonly InterestTopic[] = [
  {
    slug: 'technology',
    label: 'Technology',
    blurb: 'Hardware, software and everyday gadgets',
    keywords: ['tech', 'gadget', 'hardware', 'device', 'electronics'],
  },
  {
    slug: 'programming',
    label: 'Programming',
    blurb: 'Code, frameworks and the craft behind them',
    keywords: ['code', 'coding', 'program', 'dev', 'software', 'web', 'stack'],
  },
  {
    slug: 'gaming',
    label: 'Gaming',
    blurb: 'Games, consoles and esports',
    keywords: ['game', 'gaming', 'console', 'xbox', 'playstation', 'nintendo', 'esports'],
  },
  {
    slug: 'science',
    label: 'Science',
    blurb: 'Research, discoveries and experiments',
    keywords: ['science', 'physics', 'biology', 'chemistry', 'research', 'space', 'nasa'],
  },
  {
    slug: 'art',
    label: 'Art & design',
    blurb: 'Illustration, design and visual work',
    keywords: ['art', 'design', 'illustrat', 'drawing', 'sketch', 'creative', 'graphic'],
  },
  {
    slug: 'music',
    label: 'Music',
    blurb: 'Albums, artists and production',
    keywords: ['music', 'song', 'album', 'band', 'audio', 'producer', 'guitar'],
  },
  {
    slug: 'movies',
    label: 'Film & TV',
    blurb: 'Cinema, series and criticism',
    keywords: ['movie', 'film', 'cinema', 'tv', 'series', 'anime', 'actor'],
  },
  {
    slug: 'sports',
    label: 'Sports',
    blurb: 'Matches, teams and athletes',
    keywords: ['sport', 'football', 'soccer', 'basketball', 'cricket', 'f1', 'racing', 'tennis'],
  },
  {
    slug: 'news',
    label: 'News',
    blurb: 'Current events and discussion',
    keywords: ['news', 'world', 'politic', 'current event', 'debate'],
  },
  {
    slug: 'business',
    label: 'Business',
    blurb: 'Startups, money and work',
    keywords: ['business', 'startup', 'finance', 'money', 'invest', 'career', 'marketing', 'economy'],
  },
  {
    slug: 'health',
    label: 'Health & fitness',
    blurb: 'Training, nutrition and wellbeing',
    keywords: ['health', 'fitness', 'workout', 'nutrition', 'diet', 'mental', 'wellness', 'gym'],
  },
  {
    slug: 'food',
    label: 'Food',
    blurb: 'Recipes, restaurants and strong opinions',
    keywords: ['food', 'recipe', 'cook', 'baking', 'restaurant', 'chef', 'vegan'],
  },
  {
    slug: 'travel',
    label: 'Travel',
    blurb: 'Places, trips and practical advice',
    keywords: ['travel', 'trip', 'tourism', 'destination', 'backpack', 'holiday'],
  },
  {
    slug: 'books',
    label: 'Books',
    blurb: 'Reading, writing and literature',
    keywords: ['book', 'reading', 'novel', 'literature', 'author', 'poetry'],
  },
  {
    slug: 'photography',
    label: 'Photography',
    blurb: 'Cameras, lenses and technique',
    keywords: ['photo', 'camera', 'lens', 'photograph'],
  },
  {
    slug: 'cars',
    label: 'Cars',
    blurb: 'Vehicles, engines and driving',
    keywords: ['car', 'auto', 'vehicle', 'driving', 'motor', 'tesla', 'bike', 'engine'],
  },
  {
    slug: 'home',
    label: 'Home & DIY',
    blurb: 'Repairs, gardens and making things',
    keywords: ['home', 'diy', 'decor', 'garden', 'repair', 'woodwork', 'craft', 'renovat'],
  },
  {
    slug: 'pets',
    label: 'Pets',
    blurb: 'Animals you live with',
    keywords: ['pet', 'dog', 'cat', 'animal', 'puppy', 'kitten'],
  },
  {
    slug: 'learning',
    label: 'Learning',
    blurb: 'Courses, languages and study',
    keywords: ['learn', 'study', 'language', 'course', 'education', 'school', 'student', 'exam'],
  },
] as const;

/** Fewest topics a member has to pick before their feed can be personalised. */
export const MIN_INTEREST_TOPICS = 3;

const TOPICS_BY_SLUG = new Map(INTEREST_TOPICS.map((t) => [t.slug, t]));

export function isKnownInterestTopic(slug: string): boolean {
  return TOPICS_BY_SLUG.has(slug);
}

export function interestTopicLabel(slug: string): string | null {
  return TOPICS_BY_SLUG.get(slug)?.label ?? null;
}

/**
 * Lowercased keywords for the given topics, de-duplicated.
 *
 * Feed matching turns these into `ILIKE '%keyword%'` patterns, so they are
 * deliberately short: long phrases cost precision without buying accuracy.
 */
export function interestKeywords(topics: readonly string[]): string[] {
  const keywords = new Set<string>();
  for (const slug of topics) {
    for (const keyword of TOPICS_BY_SLUG.get(slug)?.keywords ?? []) {
      keywords.add(keyword.toLowerCase());
    }
  }
  return [...keywords];
}

/** True when any keyword appears in `haystack`. Used for community matching. */
export function matchesInterestKeyword(
  haystack: string | null | undefined,
  keywords: readonly string[],
): boolean {
  if (!haystack) return false;
  const text = haystack.toLowerCase();
  return keywords.some((keyword) => text.includes(keyword));
}
