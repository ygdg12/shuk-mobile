import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import {
  Community,
  CommunityBan,
  CommunityInvitation,
  CommunityMember,
  CommunityRule,
  User,
} from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { CommunitiesController } from './communities.controller';
import { CommunitiesService } from './communities.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      Community,
      CommunityMember,
      CommunityRule,
      CommunityBan,
      CommunityInvitation,
      User,
    ]),
    AuthModule,
  ],
  controllers: [CommunitiesController],
  providers: [CommunitiesService],
  exports: [CommunitiesService],
})
export class CommunitiesModule {}
