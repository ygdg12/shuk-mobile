import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Community, HiddenPost, Poll, PollOption, Post, PostMedia, SavedPost, User, UserProfile, Vote } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { CommunitiesModule } from '../communities/communities.module';
import { MediaModule } from '../media/media.module';
import { PostActionsController } from './post-actions.controller';
import { CommunityPostsController, PostsController } from './posts.controller';
import { PostsService } from './posts.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      Post,
      User,
      UserProfile,
      Community,
      Poll,
      PollOption,
      PostMedia,
      SavedPost,
      HiddenPost,
      Vote,
    ]),
    AuthModule,
    CommunitiesModule,
    MediaModule,
  ],
  controllers: [PostsController, CommunityPostsController, PostActionsController],
  providers: [PostsService],
  exports: [PostsService],
})
export class PostsModule {}
