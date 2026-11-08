import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import { ALL_ENTITIES } from '@shuk/shared';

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
          migrationsRun: config.get<string>('RUN_MIGRATIONS_ON_START') === 'true',
          synchronize: config.get<string>('TYPEORM_SYNC') === 'true',
          logging: config.get<string>('TYPEORM_LOGGING') === 'true',
        };
      },
    }),
  ],
})
export class DatabaseModule {}
