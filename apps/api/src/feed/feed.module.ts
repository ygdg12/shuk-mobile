import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Post } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { PostsModule } from '../posts/posts.module';
import { PreferencesModule } from '../preferences/preferences.module';
import { FeedController } from './feed.controller';
import { FeedService } from './feed.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([Post]),
    AuthModule,
    PostsModule,
    PreferencesModule,
  ],
  controllers: [FeedController],
  providers: [FeedService],
})
export class FeedModule {}
