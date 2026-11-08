import {
  BadRequestException,
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { PostMedia } from '@shuk/shared';
import { Queue, Worker, type ConnectionOptions } from 'bullmq';
import { randomUUID } from 'crypto';
import { Repository } from 'typeorm';
import { isAllowedMime, verifyMagicBytes } from './mime.util';
import { MinioStorage } from './minio.storage';

@Injectable()
export class MediaService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(MediaService.name);
  private queue?: Queue;
  private worker?: Worker;

  constructor(
    private storage: MinioStorage,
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
    await this.storage.ensureBucket().catch(() => {
      this.logger.warn('MinIO unavailable; media uploads disabled until storage is up');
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

  async requestUpload(mimeType: string, sizeBytes: number) {
    const maxMb = Number(process.env.MEDIA_MAX_MB ?? 25);
    if (sizeBytes > maxMb * 1024 * 1024) {
      throw new BadRequestException('File too large');
    }
    if (!isAllowedMime(mimeType)) {
      throw new BadRequestException('MIME type not allowed');
    }
    const key = `quarantine/${randomUUID()}`;
    return this.storage.presignPut(key, mimeType);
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
    if (!mimeType.startsWith('image/') || !isAllowedMime(mimeType)) {
      throw new BadRequestException('That file type is not allowed for images');
    }
    const key = `quarantine/${kind}/${randomUUID()}`;
    return this.storage.presignPut(key, mimeType);
  }

  /**
   * Validates an uploaded image and promotes it out of quarantine, returning
   * the public URL to store on the member's profile. The bytes are checked
   * server-side because the client owns the presigned PUT and could have sent
   * anything with the claimed content type.
   */
  private async finalizeImage(
    kind: 'avatars' | 'banners',
    key: string,
    mimeType: string,
  ): Promise<string> {
    if (!key.startsWith(`quarantine/${kind}/`)) {
      throw new BadRequestException('Invalid upload key');
    }
    if (!mimeType.startsWith('image/') || !isAllowedMime(mimeType)) {
      throw new BadRequestException('That file type is not allowed for images');
    }
    let buf: Buffer;
    try {
      buf = await this.storage.getObjectBuffer(key);
    } catch {
      throw new BadRequestException('Upload not found; please try again');
    }
    if (!verifyMagicBytes(mimeType, buf)) {
      await this.storage.deleteObject(key).catch(() => undefined);
      throw new BadRequestException('That file does not look like a valid image');
    }
    const publishedKey = await this.storage.moveToPublished(key);
    const base = process.env.S3_PUBLIC_URL ?? '';
    return `${base}/${publishedKey}`;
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
    const entity = await this.media.save(
      this.media.create({
        postId,
        key,
        mimeType,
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

    const buf = await this.storage.getObjectBuffer(row.key);
    if (!verifyMagicBytes(row.mimeType, buf)) {
      await this.storage.deleteObject(row.key);
      row.status = 'rejected';
      await this.media.save(row);
      return;
    }

    const publishedKey = await this.storage.moveToPublished(row.key);
    row.key = publishedKey;
    row.status = 'published';
    await this.media.save(row);
  }

  async listForPost(postId: string) {
    const rows = await this.media.find({
      where: { postId, status: 'published' },
      order: { sortOrder: 'ASC' },
    });
    const base = process.env.S3_PUBLIC_URL ?? '';
    return rows.map((m) => ({
      id: m.id,
      mimeType: m.mimeType,
      url: `${base}/${m.key}`,
    }));
  }
}
