import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Comment, Post, Vote } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { VotesController } from './votes.controller';
import { VotesService } from './votes.service';

@Module({
  imports: [TypeOrmModule.forFeature([Vote, Post, Comment]), AuthModule],
  controllers: [VotesController],
  providers: [VotesService],
})
export class VotesModule {}
