import { slugify } from './slug.util';

describe('slugify', () => {
  it('lowercases and hyphenates', () => {
    expect(slugify('Tech Talk')).toBe('tech-talk');
  });

  it('strips special characters', () => {
    expect(slugify('Hello!!! World')).toBe('hello-world');
  });
});
