export interface PresignedUpload {
  uploadUrl: string;
  key: string;
  publicUrl: string;
}

export abstract class ObjectStorage {
  abstract ensureBucket(): Promise<void>;
  abstract presignPut(key: string, mimeType: string, expiresSec?: number): Promise<PresignedUpload>;
  abstract getObjectBuffer(key: string): Promise<Buffer>;
  abstract deleteObject(key: string): Promise<void>;
  abstract moveToPublished(key: string): Promise<string>;
}
