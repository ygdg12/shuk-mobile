import { createHash } from 'crypto';
import { Injectable, Logger } from '@nestjs/common';
import { isAllowedMime, normalizeMime } from './mime.util';
import { ObjectStorage, PresignedUpload } from './storage.interface';
import { signProxyUploadToken } from './media-upload-token.util';

function cleanEnv(value: string | undefined): string {
  let current = (value ?? '').trim();
  while (
    current.length >= 2 &&
    ((current.startsWith('"') && current.endsWith('"')) ||
      (current.startsWith("'") && current.endsWith("'")))
  ) {
    current = current.slice(1, -1).trim();
  }
  return current;
}

@Injectable()
export class CloudinaryStorage extends ObjectStorage {
  readonly requiresReverify = false;
  private readonly logger = new Logger(CloudinaryStorage.name);
  private readonly cloud = cleanEnv(process.env.CLOUDINARY_CLOUD_NAME);
  private readonly apiKey = cleanEnv(process.env.CLOUDINARY_API_KEY);
  private readonly apiSecret = cleanEnv(process.env.CLOUDINARY_API_SECRET);

  configured(): boolean {
    return Boolean(this.cloud && this.apiKey && this.apiSecret);
  }

  async ensureBucket(): Promise<void> {
    if (!this.configured()) {
      throw new Error('Cloudinary credentials are incomplete');
    }
    this.logger.log(`Cloudinary media enabled for cloud ${this.cloud}`);
  }

  async presignPut(
    key: string,
    mimeType: string,
    expiresSec = 900,
    sizeBytes = Number.MAX_SAFE_INTEGER,
  ): Promise<PresignedUpload> {
    const normalized = normalizeMime(mimeType);
    const token = signProxyUploadToken({
      key,
      mimeType: normalized,
      sizeBytes,
      exp: Date.now() + expiresSec * 1000,
    });
    return {
      uploadUrl: `/api/v1/media/proxy-upload?token=${token}`,
      key,
      publicUrl: this.publicUrlForKey(key, normalized),
    };
  }

  async putObject(key: string, mimeType: string, body: Buffer): Promise<void> {
    if (!this.configured()) throw new Error('Cloudinary credentials are incomplete');
    const normalized = normalizeMime(mimeType);
    if (!isAllowedMime(normalized)) throw new Error('MIME type not allowed');

    const timestamp = Math.floor(Date.now() / 1000);
    const params: Record<string, string | number | boolean> = {
      public_id: key,
      timestamp,
      overwrite: false,
      invalidate: true,
    };
    const form = new FormData();
    for (const [name, value] of Object.entries(params)) {
      form.append(name, String(value));
    }
    form.append('api_key', this.apiKey);
    form.append('signature', this.sign(params));
    form.append(
      'file',
      new Blob([Uint8Array.from(body)], { type: normalized }),
      `upload${extensionFor(normalized)}`,
    );

    const res = await fetch(this.apiUrl(normalized, 'upload'), {
      method: 'POST',
      body: form,
    });
    if (!res.ok) {
      const detail = (await res.text().catch(() => '')).slice(0, 300);
      throw new Error(`Cloudinary upload failed: ${res.status}${detail ? ` (${detail})` : ''}`);
    }
  }

  publicUrlForKey(key: string, mimeType?: string): string {
    if (!this.cloud) return '';
    const type = resourceType(mimeType);
    return `https://res.cloudinary.com/${this.cloud}/${type}/upload/${key}`;
  }

  async getObjectBuffer(key: string, mimeType?: string): Promise<Buffer> {
    const res = await fetch(this.publicUrlForKey(key, mimeType));
    if (!res.ok) throw new Error(`Cloudinary read failed: ${res.status}`);
    return Buffer.from(await res.arrayBuffer());
  }

  async deleteObject(key: string, mimeType?: string): Promise<void> {
    await this.adminCall('destroy', { public_id: key, invalidate: true }, mimeType);
  }

  async moveToPublished(key: string, mimeType?: string): Promise<string> {
    const publishedKey = key.replace(/^quarantine\//, 'published/');
    if (publishedKey === key) return key;
    await this.adminCall(
      'rename',
      { from_public_id: key, to_public_id: publishedKey, overwrite: false },
      mimeType,
    );
    return publishedKey;
  }

  private apiUrl(mimeType: string | undefined, action: string): string {
    return `https://api.cloudinary.com/v1_1/${this.cloud}/${resourceType(mimeType)}/${action}`;
  }

  private sign(params: Record<string, string | number | boolean>): string {
    const source = Object.keys(params)
      .sort()
      .map((name) => `${name}=${params[name]}`)
      .join('&');
    return createHash('sha1').update(`${source}${this.apiSecret}`).digest('hex');
  }

  private async adminCall(
    action: string,
    params: Record<string, string | number | boolean>,
    mimeType?: string,
  ): Promise<void> {
    if (!this.configured()) throw new Error('Cloudinary credentials are incomplete');
    const timestamp = Math.floor(Date.now() / 1000);
    const signable: Record<string, string | number | boolean> = {
      ...params,
      timestamp,
    };
    const form = new FormData();
    for (const [name, value] of Object.entries(signable)) {
      form.append(name, String(value));
    }
    form.append('api_key', this.apiKey);
    form.append('signature', this.sign(signable));
    const res = await fetch(this.apiUrl(mimeType, action), {
      method: 'POST',
      body: form,
    });
    if (!res.ok) {
      const detail = (await res.text().catch(() => '')).slice(0, 300);
      throw new Error(`Cloudinary ${action} failed: ${res.status}${detail ? ` (${detail})` : ''}`);
    }
  }
}

function resourceType(mimeType?: string): string {
  return mimeType && normalizeMime(mimeType).startsWith('video/') ? 'video' : 'image';
}

function extensionFor(mimeType: string): string {
  const normalized = normalizeMime(mimeType);
  if (normalized === 'image/png') return '.png';
  if (normalized === 'image/gif') return '.gif';
  if (normalized === 'image/webp') return '.webp';
  if (normalized.startsWith('video/')) return '.mp4';
  return '.jpg';
}
