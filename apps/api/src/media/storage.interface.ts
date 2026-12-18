export interface PresignedUpload {
  uploadUrl: string;
  key: string;
  publicUrl: string;
}

export abstract class ObjectStorage {
  /** Proxy storages validate bytes before storing, so re-downloading to inspect magic bytes is redundant. */
  readonly requiresReverify?: boolean;
  abstract ensureBucket(): Promise<void>;
  abstract presignPut(
    key: string,
    mimeType: string,
    expiresSec?: number,
    sizeBytes?: number,
  ): Promise<PresignedUpload>;
  abstract putObject(key: string, mimeType: string, body: Buffer): Promise<void>;
  abstract getObjectBuffer(key: string, mimeType?: string): Promise<Buffer>;
  abstract deleteObject(key: string, mimeType?: string): Promise<void>;
  abstract moveToPublished(key: string, mimeType?: string): Promise<string>;
  abstract publicUrlForKey(key: string, mimeType?: string): string;
}
