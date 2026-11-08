import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Notification, DeviceToken } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { NotificationsController } from './notifications.controller';
import { NotificationsGateway } from './notifications.gateway';
import { NotificationsService } from './notifications.service';
import { FcmPushProvider, PushProvider } from './push.provider';

@Module({
  imports: [
    TypeOrmModule.forFeature([Notification, DeviceToken]),
    JwtModule.register({}),
    AuthModule,
  ],
  controllers: [NotificationsController],
  providers: [
    NotificationsService,
    NotificationsGateway,
    FcmPushProvider,
    { provide: PushProvider, useExisting: FcmPushProvider },
  ],
  exports: [NotificationsService],
})
export class NotificationsModule {}
