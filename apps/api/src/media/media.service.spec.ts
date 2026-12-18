import {
  BadRequestException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { CloudinaryStorage } from './cloudinary.storage';
import { MediaService } from './media.service';
import { MinioStorage } from './minio.storage';
import { isAllowedMime, normalizeMime, verifyMagicBytes } from './mime.util';

const VALID_PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  'base64',
);
const VALID_JPEG = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);

describe('Media upload & CloudinaryStorage', () => {
  const envKeys = [
    'CLOUDINARY_CLOUD_NAME',
    'CLOUDINARY_API_KEY',
    'CLOUDINARY_API_SECRET',
    'S3_ENDPOINT',
    'S3_ACCESS_KEY',
    'S3_SECRET_KEY',
    'S3_BUCKET',
  ];
  const saved = new Map<string, string | undefined>();
  const origFetch = global.fetch;

  beforeEach(() => {
    for (const k of envKeys) {
      saved.set(k, process.env[k]);
      delete process.env[k];
    }
  });

  afterEach(() => {
    global.fetch = origFetch;
    for (const [k, v] of saved) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
    jest.restoreAllMocks();
  });

  it('normalizes legacy image MIME variants and validates magic bytes', () => {
    expect(normalizeMime('IMAGE/JPG; charset=utf-8')).toBe('image/jpeg');
    expect(normalizeMime('image/x-png')).toBe('image/png');
    expect(isAllowedMime('image/jpg')).toBe(true);
    expect(verifyMagicBytes('image/jpg', VALID_JPEG)).toBe(true);
    expect(verifyMagicBytes('image/png', VALID_PNG)).toBe(true);
    expect(verifyMagicBytes('image/png', VALID_JPEG)).toBe(false);
  });

  it('strips quotes on Cloudinary credentials and issues proxy upload + public URL', async () => {
    process.env.CLOUDINARY_CLOUD_NAME = '"demo-cloud"';
    process.env.CLOUDINARY_API_KEY = '"1234567890"';
    process.env.CLOUDINARY_API_SECRET = '"secret-value"';

    const storage = new CloudinaryStorage();
    expect(storage.configured()).toBe(true);

    const presigned = await storage.presignPut(
      'chat/sample-1',
      'image/jpg',
      60,
      VALID_JPEG.length,
    );
    expect(presigned.uploadUrl).toMatch(/^\/api\/v1\/media\/proxy-upload\?token=/);
    expect(presigned.publicUrl).toBe(
      'https://res.cloudinary.com/demo-cloud/image/upload/chat/sample-1',
    );
  });

  it('uploads binary buffers cleanly to Cloudinary and renames on publish', async () => {
    process.env.CLOUDINARY_CLOUD_NAME = 'demo-cloud';
    process.env.CLOUDINARY_API_KEY = '1234567890';
    process.env.CLOUDINARY_API_SECRET = 'secret-value';

    const fetchMock = jest.fn().mockResolvedValue({
      ok: true,
      text: async () => '{}',
    });
    global.fetch = fetchMock as unknown as typeof fetch;

    const storage = new CloudinaryStorage();
    await storage.putObject('quarantine/avatars/u1', 'image/png', VALID_PNG);
    const published = await storage.moveToPublished(
      'quarantine/avatars/u1',
      'image/png',
    );

    expect(published).toBe('published/avatars/u1');
    expect(fetchMock).toHaveBeenNthCalledWith(
      1,
      'https://api.cloudinary.com/v1_1/demo-cloud/image/upload',
      expect.objectContaining({ method: 'POST' }),
    );
    expect(fetchMock).toHaveBeenNthCalledWith(
      2,
      'https://api.cloudinary.com/v1_1/demo-cloud/image/rename',
      expect.objectContaining({ method: 'POST' }),
    );
  });

  it('skips redundant re-download on Cloudinary finalizeAvatar after proxy verification', async () => {
    process.env.CLOUDINARY_CLOUD_NAME = 'demo-cloud';
    process.env.CLOUDINARY_API_KEY = '1234567890';
    process.env.CLOUDINARY_API_SECRET = 'secret-value';

    const storage = new CloudinaryStorage();
    const getSpy = jest.spyOn(storage, 'getObjectBuffer');
    jest
      .spyOn(storage, 'moveToPublished')
      .mockResolvedValue('published/avatars/abc');

    const mediaRepo = {
      create: jest.fn((v) => v),
      save: jest.fn(async (v) => v),
      findOne: jest.fn(),
      find: jest.fn(),
    };
    const service = new MediaService(storage, mediaRepo as never);

    const url = await service.finalizeAvatar(
      'quarantine/avatars/abc',
      'image/jpg',
    );

    expect(getSpy).not.toHaveBeenCalled();
    expect(url).toBe(
      'https://res.cloudinary.com/demo-cloud/image/upload/published/avatars/abc',
    );
  });

  it('throws BadRequestException on invalid proxy upload tokens and invalid files', async () => {
    process.env.CLOUDINARY_CLOUD_NAME = 'demo-cloud';
    process.env.CLOUDINARY_API_KEY = '1234567890';
    process.env.CLOUDINARY_API_SECRET = 'secret-value';

    const storage = new CloudinaryStorage();
    const service = new MediaService(storage, {} as never);

    expect(() => service.verifyProxyToken('')).toThrow(BadRequestException);
    expect(() => service.verifyProxyToken('bad.token')).toThrow(
      BadRequestException,
    );

    await expect(
      service.storeProxiedUpload(
        'chat/img-1',
        'image/png',
        Buffer.from('not-a-png'),
        9,
      ),
    ).rejects.toBeInstanceOf(BadRequestException);
  });

  it('fails fast with 503 when neither Cloudinary nor S3 is configured', async () => {
    const minio = new MinioStorage();
    await expect(
      minio.presignPut('quarantine/test', 'image/jpeg', 60, 100),
    ).rejects.toBeInstanceOf(ServiceUnavailableException);
  });
});

