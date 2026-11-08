import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Community, CommunityMember, User, UserPreference } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { PreferencesController } from './preferences.controller';
import { PreferencesService } from './preferences.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([UserPreference, Community, CommunityMember, User]),
    AuthModule,
  ],
  controllers: [PreferencesController],
  providers: [PreferencesService],
  // Exported so the feed can expand a member's topics into communities without
  // reaching into this module's repositories.
  exports: [PreferencesService],
})
export class PreferencesModule {}
