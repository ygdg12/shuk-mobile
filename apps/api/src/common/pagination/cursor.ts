export interface CursorPayload {
  createdAt: string;
  id: string;
}

export interface CursorPage<T> {
  data: T[];
  nextCursor: string | null;
}

export function encodeCursor(createdAt: Date, id: string): string {
  return Buffer.from(
    JSON.stringify({ createdAt: createdAt.toISOString(), id }),
  ).toString('base64url');
}

export function decodeCursor(cursor?: string): CursorPayload | null {
  if (!cursor) return null;
  try {
    return JSON.parse(Buffer.from(cursor, 'base64url').toString()) as CursorPayload;
  } catch {
    return null;
  }
}

/**
 * Cursor for feeds that are ordered by a computed engagement score rather than
 * by time.
 *
 * A `(created_at, id)` keyset cannot be used for those: the row immediately
 * after the cursor has no known `created_at`, so advancing by it silently skips
 * or repeats rows. These feeds therefore paginate by offset instead, carried in
 * the same opaque string so clients keep the single `nextCursor` contract and do
 * not need to know which mode a given page used.
 */
export type FeedCursor =
  | { mode: 'keyset'; createdAt: string; id: string }
  | { mode: 'offset'; offset: number };

export function encodeFeedCursor(cursor: FeedCursor): string {
  return Buffer.from(JSON.stringify(cursor)).toString('base64url');
}

export function decodeFeedCursor(raw?: string): FeedCursor | null {
  if (!raw) return null;
  try {
    const parsed = JSON.parse(Buffer.from(raw, 'base64url').toString());
    if (parsed?.mode === 'keyset' && parsed.createdAt && parsed.id) {
      return parsed as FeedCursor;
    }
    if (
      parsed?.mode === 'offset' &&
      Number.isInteger(parsed.offset) &&
      parsed.offset >= 0
    ) {
      return parsed as FeedCursor;
    }
    return null;
  } catch {
    return null;
  }
}
