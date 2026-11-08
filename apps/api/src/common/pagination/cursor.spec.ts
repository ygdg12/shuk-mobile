import {
  decodeFeedCursor,
  encodeFeedCursor,
} from './cursor';

describe('feed cursor', () => {
  it('round-trips a keyset cursor', () => {
    const encoded = encodeFeedCursor({
      mode: 'keyset',
      createdAt: '2026-01-01T00:00:00.000Z',
      id: 'abc',
    });
    expect(decodeFeedCursor(encoded)).toEqual({
      mode: 'keyset',
      createdAt: '2026-01-01T00:00:00.000Z',
      id: 'abc',
    });
  });

  it('round-trips an offset cursor', () => {
    const encoded = encodeFeedCursor({ mode: 'offset', offset: 40 });
    expect(decodeFeedCursor(encoded)).toEqual({ mode: 'offset', offset: 40 });
  });

  it('is encoded, so clients cannot hand-craft one by reading it', () => {
    // This is encoding, not encryption: the payload is trivially decodable by
    // anyone. The guarantee is only that the shape is not the wire format, so
    // the API stays the sole interpreter of it. The validation tests below cover
    // the case where someone decodes it anyway.
    const encoded = encodeFeedCursor({ mode: 'offset', offset: 20 });
    expect(() => JSON.parse(encoded)).toThrow();
    expect(Buffer.from(encoded, 'base64url').toString()).toBe(
      '{"mode":"offset","offset":20}',
    );
  });

  it('returns null for absent or malformed input', () => {
    expect(decodeFeedCursor(undefined)).toBeNull();
    expect(decodeFeedCursor('')).toBeNull();
    expect(decodeFeedCursor('not-base64-json')).toBeNull();
  });

  it('rejects a cursor whose payload does not match a known mode', () => {
    // A client must not be able to smuggle an arbitrary offset through the
    // opaque string; an unknown shape is treated as no cursor at all.
    const bogus = Buffer.from(JSON.stringify({ mode: 'seek', offset: 999 })).toString(
      'base64url',
    );
    expect(decodeFeedCursor(bogus)).toBeNull();
  });

  it('rejects a negative or non-integer offset', () => {
    for (const offset of [-1, 1.5, '20', null]) {
      const raw = Buffer.from(JSON.stringify({ mode: 'offset', offset })).toString(
        'base64url',
      );
      expect(decodeFeedCursor(raw)).toBeNull();
    }
  });
});
