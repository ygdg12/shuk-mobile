import { randomBytes, timingSafeEqual } from 'crypto';
import { SessionData } from 'express-session';

/** Public path prefix the portal is served under (e.g. `/admin` behind nginx). */
export function adminBasePath(): string {
  return process.env.ADMIN_BASE_PATH ?? '';
}

export function redirectPath(path: string): string {
  const base = adminBasePath();
  return `${base}${path.startsWith('/') ? path : `/${path}`}`;
}

/** Issue (once) a per-session token for the double-submit CSRF pattern. */
export function ensureCsrfToken(session: SessionData, res: { locals?: Record<string, unknown> }): string {
  if (!session.csrfToken) {
    session.csrfToken = randomBytes(24).toString('hex');
  }
  if (res.locals) res.locals.csrfToken = session.csrfToken;
  return session.csrfToken;
}

export function verifyCsrfToken(session: SessionData, provided: unknown): boolean {
  const expected = session.csrfToken;
  const actual = typeof provided === 'string' ? provided : undefined;
  if (!expected || !actual) return false;
  const a = Buffer.from(expected);
  const b = Buffer.from(actual);
  return a.length === b.length && timingSafeEqual(a, b);
}