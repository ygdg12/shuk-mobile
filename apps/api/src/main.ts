import { ValidationPipe, VersioningType } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import helmet from 'helmet';
import { Logger } from 'nestjs-pino';
import { DataSource } from 'typeorm';
import { AppModule } from './app.module';

async function bootstrap() {
  const app = await NestFactory.create(AppModule, { bufferLogs: true });
  app.enableShutdownHooks();
  const logger = app.get(Logger);
  app.useLogger(logger);
  // Surface migration state so a deploy can be verified from the logs alone.
  try {
    const dataSource = app.get(DataSource);
    const pending = await dataSource.showMigrations();
    logger.log(
      `Migrations: ${dataSource.migrations.length} registered, pending=${pending}`,
    );
  } catch (err) {
    logger.error(`Could not inspect migrations: ${err}`);
  }
  app.use(helmet());
  // Render (and other PaaS providers) terminate TLS at a single proxy hop.
  // Trusting it makes client IPs and rate limiting behave correctly.
  const express = app.getHttpAdapter().getInstance();
  express.set('trust proxy', 1);
  const corsOrigins = process.env.CORS_ORIGINS;
  app.enableCors({
    origin:
      process.env.NODE_ENV === 'development' || corsOrigins === '*'
        ? true
        : corsOrigins?.split(',') ?? ['http://localhost:3000'],
    credentials: true,
  });
  app.setGlobalPrefix('api');
  app.enableVersioning({ type: VersioningType.URI, defaultVersion: '1' });
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );

  if (process.env.SWAGGER_ENABLED === 'true') {
    const config = new DocumentBuilder()
      .setTitle('Shuk API')
      .setVersion('1.0')
      .addBearerAuth()
      .build();
    const document = SwaggerModule.createDocument(app, config);
    SwaggerModule.setup('api/docs', app, document);
  }

  // Render injects PORT; keep API_PORT for local/Docker setups.
  const port = Number(process.env.PORT ?? process.env.API_PORT ?? 3000);
  const adminUrl = process.env.ADMIN_URL ?? 'http://localhost:3001';
  // This is a stateless JSON API that always answers with fresh data, so ETag
  // revalidation would only produce empty 304s — which mobile clients cannot
  // parse and end up reporting as a generic network failure.
  app.getHttpAdapter().getInstance().disable('etag');
  app.getHttpAdapter().getInstance().get('/', (_req: unknown, res: { json: (b: unknown) => void }) => {
    res.json({
      service: 'shuk-api',
      message: 'REST API lives under /api/v1 — this is not the admin portal.',
      health: '/api/v1/health',
      docs: process.env.SWAGGER_ENABLED === 'true' ? '/api/docs' : null,
      adminPortal: adminUrl,
    });
  });

  await app.listen(port, '0.0.0.0');
}

bootstrap();
