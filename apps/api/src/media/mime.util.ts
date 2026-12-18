const ALLOWED: Record<string, number[]> = {
  'image/jpeg': [0xff, 0xd8, 0xff],
  'image/png': [0x89, 0x50, 0x4e, 0x47],
  'image/gif': [0x47, 0x49, 0x46],
  'image/webp': [0x52, 0x49, 0x46, 0x46],
  'video/mp4': [0x00, 0x00, 0x00], // ftyp at offset 4; loose check below
};

export function normalizeMime(raw: string): string {
  const base = raw.split(';')[0].trim().toLowerCase();
  if (base === 'image/jpg' || base === 'image/pjpeg') return 'image/jpeg';
  if (base === 'image/x-png') return 'image/png';
  return base;
}

export function isAllowedMime(mime: string): boolean {
  const normalized = normalizeMime(mime);
  return normalized in ALLOWED || normalized.startsWith('video/');
}

export function verifyMagicBytes(mime: string, buf: Buffer): boolean {
  const normalized = normalizeMime(mime);
  if (normalized.startsWith('video/')) {
    return buf.length > 12 && buf.subarray(4, 8).toString() === 'ftyp';
  }
  if (normalized === 'image/webp') {
    return (
      buf.length >= 12 &&
      buf.subarray(0, 4).toString() === 'RIFF' &&
      buf.subarray(8, 12).toString() === 'WEBP'
    );
  }
  const sig = ALLOWED[normalized];
  if (!sig || buf.length < sig.length) return false;
  for (let i = 0; i < sig.length; i++) {
    if (buf[i] !== sig[i]) return false;
  }
  return true;
}
