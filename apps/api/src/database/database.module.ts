import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import { ALL_ENTITIES } from '@shuk/shared';
import { LogLevel } from 'typeorm';

function resolveSsl(
  sslValue: string | undefined,
  databaseUrl?: string,
  nodeEnv?: string,
): boolean | { rejectUnauthorized: boolean } | undefined {
  const v = sslValue?.trim().toLowerCase();
  if (v === 'false' || v === '0' || v === 'off') return false;
  if (v === 'true' || v === 'require' || v === '1') {
    return { rejectUnauthorized: false };
  }
  if (nodeEnv === 'production' && databaseUrl) {
    return { rejectUnauthorized: false };
  }
  return undefined;
}

@Module({
  imports: [
    TypeOrmModule.forRootAsync({
      imports: [ConfigModule],
      inject: [ConfigService],
      useFactory: (config: ConfigService) => {
        const databaseUrl = config.get<string>('DATABASE_URL')?.trim();
        const ssl = resolveSsl(
          config.get<string>('DATABASE_SSL'),
          databaseUrl,
          config.get<string>('NODE_ENV'),
        );

        // Honor RUN_MIGRATIONS_ON_START when it is set, but default to running
        // migrations in production so a missing or mistyped flag can never
        // leave the schema uncreated (every table query would 500 otherwise).
        const migrationFlag = config
          .get<string>('RUN_MIGRATIONS_ON_START')
          ?.trim()
          .toLowerCase();
        const migrationsRun =
          migrationFlag === 'false' ||
          migrationFlag === '0' ||
          migrationFlag === 'off'
            ? false
            : migrationFlag === 'true' ||
                migrationFlag === '1' ||
                migrationFlag === 'on'
              ? true
              : config.get<string>('NODE_ENV') === 'production';

        // Always surface migration execution so a deploy is verifiable from the
        // logs; the full query log stays opt-in via TYPEORM_LOGGING.
        const logging: 'all' | LogLevel[] =
          config.get<string>('TYPEORM_LOGGING') === 'true'
            ? 'all'
            : ['error', 'migration'];

        return {
          type: 'postgres' as const,
          // A single connection string is what managed providers (Render,
          // Neon, Supabase, ...) hand out; the discrete vars remain for local
          // dev and docker-compose.
          ...(databaseUrl
            ? { url: databaseUrl }
            : {
                host: config.get<string>('POSTGRES_HOST', 'localhost'),
                port: Number(config.get<string>('POSTGRES_PORT', '5432')),
                username: config.get<string>('POSTGRES_USER', 'shuk'),
                password: config.get<string>(
                  'POSTGRES_PASSWORD',
                  'shuk_dev_password',
                ),
                database: config.get<string>('POSTGRES_DB', 'shuk'),
              }),
          ssl,
          entities: ALL_ENTITIES,
          migrations: [__dirname + '/migrations/*.{js,ts}'],
          migrationsRun,
          synchronize: config.get<string>('TYPEORM_SYNC') === 'true',
          logging,
        };
      },
    }),
  ],
})
export class DatabaseModule {}
