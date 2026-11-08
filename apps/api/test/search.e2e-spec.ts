import { INestApplication, VersioningType } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';

describe('Search (e2e)', () => {
  let app: INestApplication;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] }).compile();
    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('api');
    app.enableVersioning({ type: VersioningType.URI, defaultVersion: '1' });
    await app.init();
  });

  afterAll(async () => {
    await app.close();
  });

  it('GET /search returns ordered buckets', async () => {
    const res = await request(app.getHttpServer()).get('/api/v1/search?q=tech').expect(200);
    expect(res.body).toHaveProperty('communities');
    expect(res.body).toHaveProperty('posts');
    expect(res.body).toHaveProperty('comments');
  });
});
