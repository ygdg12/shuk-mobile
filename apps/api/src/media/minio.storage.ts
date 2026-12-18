import {
  CreateBucketCommand,
  DeleteObjectCommand,
  GetObjectCommand,
  HeadBucketCommand,
  PutBucketPolicyCommand,
  PutObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { Injectable, ServiceUnavailableException } from '@nestjs/common';
import { ObjectStorage, PresignedUpload } from './storage.interface';

@Injectable()
export class MinioStorage extends ObjectStorage {
  readonly requiresReverify = true;
  private client: S3Client;
  private signClient: S3Client;
  private bucket: string;
  private publicBase: string;
  private configured: boolean;

  constructor() {
    super();
    // No endpoint means AWS S3; a custom endpoint means MinIO/R2/etc.
    const endpoint = process.env.S3_ENDPOINT?.trim() || undefined;
    this.bucket = process.env.S3_BUCKET ?? 'shuk-media';
    const region = process.env.S3_REGION ?? 'us-east-1';
    this.publicBase =
      process.env.S3_PUBLIC_URL?.trim() ||
      (endpoint
        ? `${endpoint}/${this.bucket}`
        : `https://${this.bucket}.s3.${region}.amazonaws.com`);
    this.configured = Boolean(
      endpoint ||
        (process.env.S3_ACCESS_KEY?.trim() &&
          process.env.S3_SECRET_KEY?.trim() &&
          process.env.S3_BUCKET?.trim()),
    );
    const credentials = {
      accessKeyId: process.env.S3_ACCESS_KEY ?? 'minioadmin',
      secretAccessKey: process.env.S3_SECRET_KEY ?? 'minioadmin',
    };
    // Server-side moves talk to storage over the internal Docker name, but the
    // presigned URLs the browser follows must carry a host it can resolve.
    // Signing with a second client that points at the client-facing endpoint is
    // what makes the PUT work; the signature still validates because the URL's
    // host matches the endpoint it was signed for.
    const publicEndpoint = process.env.S3_PUBLIC_ENDPOINT?.trim() || endpoint;
    this.client = new S3Client({
      region,
      ...(endpoint ? { endpoint, forcePathStyle: true } : {}),
      credentials,
    });
    this.signClient = new S3Client({
      region,
      ...(publicEndpoint ? { endpoint: publicEndpoint, forcePathStyle: true } : {}),
      credentials,
    });
  }

  async ensureBucket(): Promise<void> {
    // On hosts without object storage configured, skip the startup probe
    // instead of waiting on a connection to the localhost default.
    if (!process.env.S3_ENDPOINT?.trim()) return;
    try {
      await this.client.send(new HeadBucketCommand({ Bucket: this.bucket }));
    } catch {
      await this.client.send(new CreateBucketCommand({ Bucket: this.bucket }));
    }
    // Published objects are served straight from the bucket by URL, so the
    // bucket has to allow anonymous reads. Uploads still require a presigned
    // PUT, which is what gates writes.
    await this.client.send(
      new PutBucketPolicyCommand({
        Bucket: this.bucket,
        Policy: JSON.stringify({
          Version: '2012-10-17',
          Statement: [
            {
              Effect: 'Allow',
              Principal: { AWS: ['*'] },
              Action: ['s3:GetObject'],
              Resource: [`arn:aws:s3:::${this.bucket}/*`],
            },
          ],
        }),
      }),
    );
  }

  async presignPut(
    key: string,
    mimeType: string,
    expiresSec = 900,
    _sizeBytes?: number,
  ): Promise<PresignedUpload> {
    if (!this.configured) {
      throw new ServiceUnavailableException(
        'Media uploads are not configured on this server. Set CLOUDINARY_* or S3_* environment variables.',
      );
    }
    const cmd = new PutObjectCommand({
      Bucket: this.bucket,
      Key: key,
      ContentType: mimeType,
    });
    const uploadUrl = await getSignedUrl(this.signClient, cmd, { expiresIn: expiresSec });
    return {
      uploadUrl,
      key,
      publicUrl: this.publicUrlForKey(key, mimeType),
    };
  }

  async putObject(key: string, mimeType: string, body: Buffer): Promise<void> {
    await this.client.send(
      new PutObjectCommand({
        Bucket: this.bucket,
        Key: key,
        Body: body,
        ContentType: mimeType,
      }),
    );
  }

  publicUrlForKey(key: string, _mimeType?: string): string {
    return `${this.publicBase}/${key}`;
  }

  async getObjectBuffer(key: string, _mimeType?: string): Promise<Buffer> {
    const res = await this.client.send(
      new GetObjectCommand({ Bucket: this.bucket, Key: key }),
    );
    const stream = res.Body;
    if (!stream) return Buffer.alloc(0);
    const chunks: Buffer[] = [];
    for await (const chunk of stream as AsyncIterable<Buffer>) {
      chunks.push(Buffer.from(chunk));
    }
    return Buffer.concat(chunks);
  }

  async deleteObject(key: string, _mimeType?: string): Promise<void> {
    await this.client.send(new DeleteObjectCommand({ Bucket: this.bucket, Key: key }));
  }

  async moveToPublished(key: string, _mimeType?: string): Promise<string> {
    const publishedKey = key.replace(/^quarantine\//, 'published/');
    if (publishedKey === key) return key;
    const buf = await this.getObjectBuffer(key);
    await this.client.send(
      new PutObjectCommand({ Bucket: this.bucket, Key: publishedKey, Body: buf }),
    );
    await this.deleteObject(key);
    return publishedKey;
  }
}
