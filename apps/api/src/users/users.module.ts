import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Comment, Post, User, UserPreference, UserProfile } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { MediaModule } from '../media/media.module';
import { PostsModule } from '../posts/posts.module';
import { UsersController } from './users.controller';
import { UsersService } from './users.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([User, UserProfile, UserPreference, Post, Comment]),
    AuthModule,
    PostsModule,
    MediaModule,
  ],
  controllers: [UsersController],
  providers: [UsersService],
})
export class UsersModule {}
