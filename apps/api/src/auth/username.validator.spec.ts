import { validateUsername } from './username.validator';
import {
  MAX_USERNAME_LENGTH,
  buildUsernameCandidate,
} from './username-suggester';

describe('buildUsernameCandidate', () => {
  it('produces a name the validator accepts', () => {
    for (let i = 0; i < 200; i += 1) {
      expect(validateUsername(buildUsernameCandidate())).toBeNull();
    }
  });

  it('never exceeds the maximum length', () => {
    for (let i = 0; i < 200; i += 1) {
      expect(buildUsernameCandidate().length).toBeLessThanOrEqual(
        MAX_USERNAME_LENGTH,
      );
    }
  });

  it('keeps the numeric tail when truncating long words', () => {
    const candidate = buildUsernameCandidate(() => 0.999999);
    expect(candidate.endsWith('_999')).toBe(true);
  });

  it('is deterministic for a pinned random source', () => {
    expect(buildUsernameCandidate(() => 0)).toBe(
      buildUsernameCandidate(() => 0),
    );
  });

  it('varies with the random source', () => {
    const names = new Set(
      Array.from({ length: 50 }, (_, i) => buildUsernameCandidate(() => i / 50)),
    );
    expect(names.size).toBeGreaterThan(1);
  });
});

describe('validateUsername', () => {
  it('rejects reserved names', () => {
    expect(validateUsername('admin')).not.toBeNull();
  });

  it('rejects "guest" so no real account can impersonate a guest', () => {
    expect(validateUsername('guest')).not.toBeNull();
    expect(validateUsername('GUEST')).not.toBeNull();
  });

  it('accepts valid names', () => {
    expect(validateUsername('cool_user1')).toBeNull();
  });
});