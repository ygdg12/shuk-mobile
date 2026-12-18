import { createHmac, timingSafeEqual } from 'crypto';

export interface ProxyUploadTokenPayload {
  key: string;
  mimeType: string;
  sizeBytes: number;
  exp: number;
}

const secret = () =>
  process.env.MEDIA_UPLOAD_SIGNING_SECRET?.trim() ||
  process.env.JWT_ACCESS_SECRET ||
  'shuk-media-upload-secret';

const sign = (value: string) => createHmac('sha256', secret()).update(value).digest('hex');

export function signProxyUploadToken(payload: ProxyUploadTokenPayload): string {
  const body = Buffer.from(JSON.stringify(payload)).toString('base64url');
  return `${body}.${sign(body)}`;
}

export function verifyProxyUploadToken(token: string): ProxyUploadTokenPayload {
  const [body, signature] = token.split('.');
  if (!body || !signature) throw new Error('Invalid upload token');
  const expected = sign(body);
  const a = Buffer.from(signature);
  const b = Buffer.from(expected);
  if (a.length !== b.length || !timingSafeEqual(a, b)) {
    throw new Error('Invalid upload token');
  }
  const payload = JSON.parse(
    Buffer.from(body, 'base64url').toString('utf8'),
  ) as ProxyUploadTokenPayload;
  if (
    !payload.key ||
    !payload.mimeType ||
    !Number.isFinite(payload.sizeBytes) ||
    !Number.isFinite(payload.exp) ||
    payload.exp < Date.now()
  ) {
    throw new Error('Invalid upload token');
  }
  return payload;
}
