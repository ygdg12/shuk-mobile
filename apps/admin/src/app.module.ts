import { Module } from '@nestjs/common';

import { ConfigModule, ConfigService } from '@nestjs/config';

import { APP_GUARD } from '@nestjs/core';

import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';

import { TypeOrmModule } from '@nestjs/typeorm';

import { LoggerModule } from 'nestjs-pino';

import { ALL_ENTITIES, Ad, AdminAuditLog, AdminUser, Notification, Report, User } from '@shuk/shared';

import { AdminActionsController } from './admin-actions.controller';

import { AdminAuditService } from './admin-audit.service';

import { AdminAuthController } from './admin-auth.controller';

import { AdminPortalService } from './admin-portal.service';

import { AdminUiController } from './admin-ui.controller';

import { AdminAdsController } from './admin-ads.controller';

import { AdminAdsService } from './admin-ads.service';

import { AdminUploadsService } from './admin-uploads.service';

import { HealthController } from './health.controller';

import { CsrfGuard } from './common/csrf.guard';



@Module({

  imports: [

    ConfigModule.forRoot({ isGlobal: true, envFilePath: ['.env', '../../.env'] }),

    ThrottlerModule.forRoot([{ name: 'default', ttl: 60_000, limit: 60 }]),

    LoggerModule.forRoot({

      pinoHttp: {

        transport:

          process.env.NODE_ENV !== 'production'

            ? { target: 'pino-pretty', options: { singleLine: true } }

            : undefined,

      },

    }),

    TypeOrmModule.forRootAsync({

      imports: [ConfigModule],

      inject: [ConfigService],

      useFactory: (config: ConfigService) => ({

        type: 'postgres' as const,

        host: config.get<string>('POSTGRES_HOST', 'localhost'),

        port: Number(config.get<string>('POSTGRES_PORT', '5432')),

        username: config.get<string>('POSTGRES_USER', 'shuk'),

        password: config.get<string>('POSTGRES_PASSWORD', 'shuk_dev_password'),

        database: config.get<string>('POSTGRES_DB', 'shuk'),

        entities: ALL_ENTITIES,

        synchronize: false,

      }),

    }),

    TypeOrmModule.forFeature([AdminUser, AdminAuditLog, User, Report, Notification, Ad]),

  ],

  controllers: [

    AdminUiController,

    HealthController,

    AdminAuthController,

    AdminActionsController,

    AdminAdsController,

  ],

  providers: [

    AdminAuditService,

    AdminPortalService,

    AdminAdsService,

    AdminUploadsService,

    { provide: APP_GUARD, useClass: CsrfGuard },

    { provide: APP_GUARD, useClass: ThrottlerGuard },

  ],

})

export class AppModule {}

