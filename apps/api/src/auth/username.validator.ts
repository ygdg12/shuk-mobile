const RESERVED = new Set([
  'admin',
  'administrator',
  'moderator',
  'mod',
  'support',
  'help',
  'shuk',
  'system',
  'root',
  'null',
  'undefined',
  // Guests browse under a fixed "guest" identity, so no real account may
  // claim the name.
  'guest',
]);

const USERNAME_RE = /^[a-zA-Z0-9_]{3,20}$/;

export function validateUsername(username: string): string | null {
  if (!USERNAME_RE.test(username)) {
    return 'Username must be 3–20 characters and contain only letters, numbers, and underscores';
  }
  if (RESERVED.has(username.toLowerCase())) {
    return 'This username is reserved';
  }
  return null;
}
