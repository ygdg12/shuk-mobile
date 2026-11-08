import { validateUsername } from './username.validator';

/** Upper bound enforced by `USERNAME_RE` in the username validator. */
export const MAX_USERNAME_LENGTH = 20;

const ADJECTIVES = [
  'happy', 'grumpy', 'sleepy', 'spicy', 'wobbly', 'cosmic', 'turbo', 'fuzzy',
  'sassy', 'chunky', 'bouncy', 'dizzy', 'jazzy', 'salty', 'giddy', 'moody',
  'peppy', 'zesty', 'wonky', 'plucky', 'nifty', 'dandy', 'breezy', 'crusty',
  'freckled', 'jolly', 'mellow', 'snappy', 'wiggly', 'brave', 'cheeky',
  'clumsy', 'dreamy', 'fluffy', 'goofy', 'hungry', 'janky', 'kooky', 'loony',
  'mushy', 'nervy', 'pranky', 'quirky', 'rustic', 'spooky', 'twisty', 'zippy',
  'bubbly', 'chatty', 'dopey', 'eager', 'gleeful', 'jumpy',
] as const;

const ANIMALS = [
  'tiger', 'otter', 'panda', 'koala', 'walrus', 'badger', 'pigeon', 'ferret',
  'gecko', 'marmot', 'narwhal', 'ocelot', 'pelican', 'quokka', 'rabbit', 'seal',
  'tapir', 'vulture', 'wombat', 'yak', 'zebra', 'alpaca', 'baboon', 'cheetah',
  'dolphin', 'flamingo', 'gerbil', 'hamster', 'iguana', 'jaguar', 'lemur',
  'manatee', 'newt', 'osprey', 'platypus', 'raven', 'shrew', 'toad', 'vole',
] as const;

/**
 * Three random digits. Wide enough that collisions stay rare even for a
 * popular adjective/animal pair, narrow enough to stay readable.
 */
function randomSuffix(rnd: () => number): string {
  return String(100 + Math.floor(rnd() * 900));
}

function pick<T>(list: readonly T[], rnd: () => number): T {
  return list[Math.floor(rnd() * list.length)];
}

/**
 * Builds one playful `adjective_animal_NNN` candidate that satisfies
 * `validateUsername`. The random source is injectable so tests can pin it.
 */
export function buildUsernameCandidate(rnd: () => number = Math.random): string {
  const suffix = randomSuffix(rnd);
  // Reserve room for the joining underscores and the suffix so the numeric
  // tail is never truncated off.
  const wordBudget = MAX_USERNAME_LENGTH - suffix.length - 2;
  const adjective = pick(ADJECTIVES, rnd).slice(0, Math.floor(wordBudget / 2));
  const animal = pick(ANIMALS, rnd).slice(0, wordBudget - adjective.length);
  const candidate = `${adjective}_${animal}_${suffix}`;

  if (validateUsername(candidate) !== null) {
    // Cannot happen with the bundled word lists, but the generator must never
    // hand back something the validator would reject.
    return `user_${suffix}`;
  }
  return candidate;
}