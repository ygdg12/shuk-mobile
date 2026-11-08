import {
  CreateBucketCommand,
  DeleteObjectCommand,
  HeadBucketCommand,
  PutObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { Injectable, Logger, OnModuleInit } from '@nestjs/common';

export interface StoredImage {
  key: string;
  url: string;
}

/**
 * Object-storage client for ad images. Backed by the same MinIO bucket the
 * API uses for post media, so the URLs the app receives are interchangeable.
 */
@Injectable()
export class AdminUploadsService implements OnModuleInit {
  private readonly logger = new Logger(AdminUploadsService.name);
  private readonly client: S3Client;
  private readonly bucket: string;
  private readonly publicBase: string;

  constructor() {
    const endpoint = process.env.S3_ENDPOINT ?? 'http://localhost:9010';
    this.bucket = process.env.S3_BUCKET ?? 'shuk-media';
    this.publicBase =
      process.env.S3_PUBLIC_URL ?? `${endpoint}/${this.bucket}`;
    this.client = new S3Client({
      region: process.env.S3_REGION ?? 'us-east-1',
      endpoint,
      forcePathStyle: true,
      credentials: {
        accessKeyId: process.env.S3_ACCESS_KEY ?? 'minioadmin',
        secretAccessKey: process.env.S3_SECRET_KEY ?? 'minioadmin',
      },
    });
  }

  async onModuleInit() {
    try {
      await this.client.send(new HeadBucketCommand({ Bucket: this.bucket }));
    } catch {
      try {
        await this.client.send(new CreateBucketCommand({ Bucket: this.bucket }));
      } catch {
        this.logger.warn(
          'Object storage unavailable; ad image uploads will fail until it is up',
        );
      }
    }
  }

  async putImage(key: string, buffer: Buffer, mimeType: string): Promise<StoredImage> {
    await this.client.send(
      new PutObjectCommand({
        Bucket: this.bucket,
        Key: key,
        Body: buffer,
        ContentType: mimeType,
      }),
    );
    return { key, url: `${this.publicBase}/${key}` };
  }

  async deleteImage(key: string): Promise<void> {
    if (!key) return;
    try {
      await this.client.send(
        new DeleteObjectCommand({ Bucket: this.bucket, Key: key }),
      );
    } catch {
      this.logger.warn(`Could not delete ${key} from object storage`);
    }
  }
}