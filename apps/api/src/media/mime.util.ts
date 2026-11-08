const ALLOWED: Record<string, number[]> = {
  'image/jpeg': [0xff, 0xd8, 0xff],
  'image/png': [0x89, 0x50, 0x4e, 0x47],
  'image/gif': [0x47, 0x49, 0x46],
  'image/webp': [0x52, 0x49, 0x46, 0x46],
  'video/mp4': [0x00, 0x00, 0x00], // ftyp at offset 4; loose check below
};

export function isAllowedMime(mime: string): boolean {
  return mime in ALLOWED || mime.startsWith('video/');
}

export function verifyMagicBytes(mime: string, buf: Buffer): boolean {
  if (mime.startsWith('video/')) {
    return buf.length > 12 && buf.subarray(4, 8).toString() === 'ftyp';
  }
  const sig = ALLOWED[mime];
  if (!sig) return false;
  for (let i = 0; i < sig.length; i++) {
    if (buf[i] !== sig[i]) return false;
  }
  return true;
}
