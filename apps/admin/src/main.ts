import { NestFactory } from '@nestjs/core';
import { NestExpressApplication } from '@nestjs/platform-express';
import { join } from 'path';
import helmet from 'helmet';
import { Logger } from 'nestjs-pino';
import session from 'express-session';
import hbs from 'hbs';
import { AppModule } from './app.module';
import { adminBasePath } from './common/security.util';

const devSiteSecret = 'dev-admin-session-change-me!!';

function buildSessionStore() {
  const useRedis =
    (process.env.REDIS_SESSION_STORE ?? 'false').toLowerCase() === 'true';
  if (!useRedis) return undefined;

  try {
    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const redisMod = require('connect-redis');
    // v7 exposes { RedisStore }; v6 exposed the class as the module itself.
    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const RedisStore = redisMod.RedisStore ?? redisMod.default ?? redisMod;
    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const { createClient } = require('redis');
    const client = createClient({
      url: `redis://${process.env.REDIS_HOST ?? 'localhost'}:${process.env.REDIS_PORT ?? 6379}`,
    });
    client.on('error', () => undefined);
    // Never let an unreachable Redis crash the admin process; requests just
    // wait for the fallback session behaviour instead.
    client.connect().catch(() => undefined);
    return new RedisStore({ client });
  } catch (err) {
    console.warn('Redis session store unavailable, falling back to MemoryStore:', (err as Error).message);
    return undefined;
  }
}

async function bootstrap() {
  const app = await NestFactory.create<NestExpressApplication>(AppModule, {
    bufferLogs: true,
  });
  app.useLogger(app.get(Logger));
  app.set('trust proxy', 1);

  app.use(
    helmet({
      contentSecurityPolicy: {
        directives: {
          defaultSrc: ["'self'"],
          scriptSrc: [
            "'self'",
            "'unsafe-inline'",
            // Tailwind browser build compiles the utility classes in the browser.
            "'unsafe-eval'",
            'cdn.jsdelivr.net',
          ],
          styleSrc: ["'self'", "'unsafe-inline'", 'cdn.jsdelivr.net'],
          imgSrc: ["'self'", 'data:', 'blob:'],
          connectSrc: ["'self'"],
        },
      },
    }),
  );

  if (
    process.env.NODE_ENV === 'production' &&
    (process.env.ADMIN_SESSION_SECRET ?? devSiteSecret) === devSiteSecret
  ) {
    throw new Error(
      'ADMIN_SESSION_SECRET must be set to a strong value in production',
    );
  }

  app.use(
    session({
      name: 'shuk_admin_sid',
      secret: process.env.ADMIN_SESSION_SECRET ?? devSiteSecret,
      resave: false,
      saveUninitialized: false,
      store: buildSessionStore(),
      cookie: {
        httpOnly: true,
        sameSite: 'lax',
        secure: process.env.NODE_ENV === 'production',
        maxAge: 60 * 60 * 1000,
      },
    }),
  );

  // In development the source views are bind-mounted, so read them directly
  // instead of relying on the compiled copy staying in sync.
  const viewsDir =
    process.env.NODE_ENV === 'production'
      ? join(__dirname, 'views')
      : join(__dirname, '..', 'src', 'views');
  app.setBaseViewsDir(viewsDir);
  app.setViewEngine('hbs');
  hbs.registerPartials(join(viewsDir, 'partials'));
  (
    hbs as unknown as {
      registerHelper: (name: string, fn: (...args: unknown[]) => unknown) => void;
    }
  ).registerHelper('eq', (a: unknown, b: unknown) => a === b);

  // Available to every template as {{base}} so links survive a path prefix.
  (app.getHttpAdapter().getInstance() as { locals: Record<string, unknown> })
    .locals.base = adminBasePath();

  const port = Number(process.env.ADMIN_PORT ?? 3001);
  await app.listen(port, '0.0.0.0');
}

bootstrap();