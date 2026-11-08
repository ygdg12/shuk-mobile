import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import {
  Comment,
  CommunityBan,
  CommunityMember,
  ModerationAction,
  Post,
  Report,
} from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { ModerationController } from './moderation.controller';
import { ModerationService } from './moderation.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      Post,
      Comment,
      CommunityMember,
      CommunityBan,
      ModerationAction,
      Report,
    ]),
    AuthModule,
    NotificationsModule,
  ],
  controllers: [ModerationController],
  providers: [ModerationService],
})
export class ModerationModule {}
