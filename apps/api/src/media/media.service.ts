import {
  BadRequestException,
  Injectable,
  Inject,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { PostMedia } from '@shuk/shared';
import { Queue, Worker, type ConnectionOptions } from 'bullmq';
import { randomUUID } from 'crypto';
import { Repository } from 'typeorm';
import { verifyProxyUploadToken } from './media-upload-token.util';
import { isAllowedMime, normalizeMime, verifyMagicBytes } from './mime.util';
import { ObjectStorage } from './storage.interface';

@Injectable()
export class MediaService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(MediaService.name);
  private queue?: Queue;
  private worker?: Worker;

  constructor(
    @Inject(ObjectStorage) private storage: ObjectStorage,
    @InjectRepository(PostMedia) private media: Repository<PostMedia>,
  ) {}

  /**
   * BullMQ is optional. Hosted free tiers often have no Redis, so when neither
   * REDIS_URL nor REDIS_HOST is set media validation runs inline instead of
   * opening a connection that would retry forever.
   */
  private redisConnection(): ConnectionOptions | null {
    const enabled = process.env.REDIS_ENABLED?.trim().toLowerCase();
    if (enabled === 'false' || enabled === '0' || enabled === 'off') return null;

    const url = process.env.REDIS_URL?.trim();
    if (url) {
      const tls = process.env.REDIS_TLS?.trim().toLowerCase();
      if (tls === 'true' || tls === 'require' || tls === '1') {
        return { url, maxRetriesPerRequest: null, tls: {} };
      }
      if (url.startsWith('rediss://')) {
        return { url, maxRetriesPerRequest: null };
      }
      return { url, maxRetriesPerRequest: null };
    }

    const host = process.env.REDIS_HOST?.trim();
    if (!host) return null;

    const tls = process.env.REDIS_TLS?.trim().toLowerCase();
    return {
      host,
      port: Number(process.env.REDIS_PORT ?? 6379),
      username: process.env.REDIS_USER?.trim() || undefined,
      password: process.env.REDIS_PASSWORD?.trim() || undefined,
      db: process.env.REDIS_DB ? Number(process.env.REDIS_DB) : undefined,
      tls: tls === 'true' || tls === 'require' || tls === '1' ? {} : undefined,
      maxRetriesPerRequest: null,
    };
  }

  async onModuleInit() {
    await this.storage.ensureBucket().catch((err) => {
      this.logger.warn(
        `Media storage unavailable until configured (${err instanceof Error ? err.message : String(err)})`,
      );
    });

    const connection = this.redisConnection();
    if (!connection) {
      this.logger.log('Redis not configured; media validation runs inline');
      return;
    }

    try {
      this.queue = new Queue('media-process', { connection });
      this.queue.on('error', (err) => {
        this.logger.warn(`Media queue error: ${err.message}`);
      });
      this.worker = new Worker(
        'media-process',
        async (job) => this.processMedia(job.data.mediaId as string),
        { connection },
      );
      this.worker.on('error', (err) => {
        this.logger.warn(`Media worker error: ${err.message}`);
      });
      this.worker.on('failed', (job, err) => {
        this.logger.warn(`Media job ${job?.id ?? '?'} failed: ${err.message}`);
      });
      this.logger.log('Media processing queue enabled');
    } catch (err) {
      this.logger.warn(
        `Redis unavailable; media validation runs inline: ${
          err instanceof Error ? err.message : String(err)
        }`,
      );
    }
  }

  async onModuleDestroy() {
    await this.worker?.close().catch(() => undefined);
    await this.queue?.close().catch(() => undefined);
  }

  publicUrlForKey(key: string, mimeType?: string): string {
    return this.storage.publicUrlForKey(key, mimeType);
  }

  verifyProxyToken(token: string) {
    if (!token || typeof token !== 'string') {
      throw new BadRequestException('Missing upload token');
    }
    try {
      return verifyProxyUploadToken(token);
    } catch {
      throw new BadRequestException('Invalid or expired upload token');
    }
  }

  async storeProxiedUpload(
    key: string,
    mimeType: string,
    body: Buffer,
    expectedSize: number,
  ) {
    if (!key.startsWith('quarantine/') && !key.startsWith('chat/')) {
      throw new BadRequestException('Invalid upload key');
    }
    const normalized = normalizeMime(mimeType);
    if (!isAllowedMime(normalized)) {
      throw new BadRequestException('MIME type not allowed');
    }
    const maxMb = Number(process.env.MEDIA_MAX_MB ?? 25);
    if (body.length !== expectedSize || body.length > maxMb * 1024 * 1024) {
      throw new BadRequestException('Upload size does not match the request');
    }
    if (!verifyMagicBytes(normalized, body)) {
      throw new BadRequestException('That file does not look like a valid upload');
    }
    await this.storage.putObject(key, normalized, body);
  }

  async requestUpload(
    mimeType: string,
    sizeBytes: number,
    scope: 'post' | 'chat' = 'post',
  ) {
    const maxMb = Number(process.env.MEDIA_MAX_MB ?? 25);
    if (sizeBytes > maxMb * 1024 * 1024) {
      throw new BadRequestException('File too large');
    }
    const normalized = normalizeMime(mimeType);
    if (!isAllowedMime(normalized)) {
      throw new BadRequestException('MIME type not allowed');
    }
    const prefix = scope === 'chat' ? 'chat' : 'quarantine';
    const key = `${prefix}/${randomUUID()}`;
    return this.storage.presignPut(key, normalized, undefined, sizeBytes);
  }

  /**
   * Presigns a direct upload for a profile image (avatar or banner). Each kind
   * lives under its own prefix so the matching finalize step can insist on
   * redeeming only the uploads it handed out.
   */
  private requestImageUpload(
    kind: 'avatars' | 'banners',
    mimeType: string,
    sizeBytes: number,
  ) {
    const maxMb = Number(process.env.MEDIA_MAX_MB ?? 25);
    if (sizeBytes > maxMb * 1024 * 1024) {
      throw new BadRequestException('File too large');
    }
    const normalized = normalizeMime(mimeType);
    if (!normalized.startsWith('image/') || !isAllowedMime(normalized)) {
      throw new BadRequestException('That file type is not allowed for images');
    }
    const key = `quarantine/${kind}/${randomUUID()}`;
    return this.storage.presignPut(key, normalized, undefined, sizeBytes);
  }

  /**
   * Validates an uploaded image and promotes it out of quarantine, returning
   * the public URL to store on the member's profile. Direct presigned PUTs
   * are re-read server-side; proxy uploads (`requiresReverify === false`) were
   * already verified on receipt before writing to object storage.
   */
  private async finalizeImage(
    kind: 'avatars' | 'banners',
    key: string,
    mimeType: string,
  ): Promise<string> {
    if (!key.startsWith(`quarantine/${kind}/`)) {
      throw new BadRequestException('Invalid upload key');
    }
    const normalized = normalizeMime(mimeType);
    if (!normalized.startsWith('image/') || !isAllowedMime(normalized)) {
      throw new BadRequestException('That file type is not allowed for images');
    }
    if (this.storage.requiresReverify !== false) {
      let buf: Buffer;
      try {
        buf = await this.storage.getObjectBuffer(key, normalized);
      } catch {
        throw new BadRequestException('Upload not found; please try again');
      }
      if (!verifyMagicBytes(normalized, buf)) {
        await this.storage.deleteObject(key, normalized).catch(() => undefined);
        throw new BadRequestException('That file does not look like a valid image');
      }
    }
    try {
      const publishedKey = await this.storage.moveToPublished(key, normalized);
      return this.storage.publicUrlForKey(publishedKey, normalized);
    } catch {
      throw new BadRequestException('Upload not found; please try again');
    }
  }

  requestAvatarUpload(mimeType: string, sizeBytes: number) {
    return this.requestImageUpload('avatars', mimeType, sizeBytes);
  }

  finalizeAvatar(key: string, mimeType: string) {
    return this.finalizeImage('avatars', key, mimeType);
  }

  requestBannerUpload(mimeType: string, sizeBytes: number) {
    return this.requestImageUpload('banners', mimeType, sizeBytes);
  }

  finalizeBanner(key: string, mimeType: string) {
    return this.finalizeImage('banners', key, mimeType);
  }

  async attachToPost(postId: string, key: string, mimeType: string, sortOrder = 0) {
    const normalized = normalizeMime(mimeType);
    const entity = await this.media.save(
      this.media.create({
        postId,
        key,
        mimeType: normalized,
        sortOrder,
        status: 'quarantine',
      }),
    );
    if (this.queue) {
      try {
        await this.queue.add(
          'validate',
          { mediaId: entity.id },
          { attempts: 3, backoff: { type: 'exponential', delay: 2000 } },
        );
        return entity;
      } catch (err) {
        this.logger.warn(
          `Could not enqueue media validation; processing inline: ${
            err instanceof Error ? err.message : String(err)
          }`,
        );
      }
    }
    await this.processMedia(entity.id);
    return entity;
  }

  async processMedia(mediaId: string) {
    const row = await this.media.findOne({ where: { id: mediaId } });
    if (!row || row.status !== 'quarantine') return;

    const normalized = normalizeMime(row.mimeType);
    if (this.storage.requiresReverify !== false) {
      const buf = await this.storage.getObjectBuffer(row.key, normalized);
      if (!verifyMagicBytes(normalized, buf)) {
        await this.storage.deleteObject(row.key, normalized);
        row.status = 'rejected';
        await this.media.save(row);
        return;
      }
    }

    const publishedKey = await this.storage.moveToPublished(row.key, normalized);
    row.key = publishedKey;
    row.mimeType = normalized;
    row.status = 'published';
    await this.media.save(row);
  }

  async listForPost(postId: string) {
    const rows = await this.media.find({
      where: { postId, status: 'published' },
      order: { sortOrder: 'ASC' },
    });
    return rows.map((m) => ({
      id: m.id,
      mimeType: m.mimeType,
      url: this.storage.publicUrlForKey(m.key, m.mimeType),
    }));
  }
}
