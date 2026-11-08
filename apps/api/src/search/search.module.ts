import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Comment, Community, Post } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { SearchController } from './search.controller';
import { SearchService } from './search.service';

@Module({
  imports: [TypeOrmModule.forFeature([Community, Post, Comment]), AuthModule],
  controllers: [SearchController],
  providers: [SearchService],
})
export class SearchModule {}
