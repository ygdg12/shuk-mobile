import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { OptionalJwtAuthGuard } from '../auth/optional-jwt.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { CreatePostDto } from './dto/post.dto';
import { PostsService } from './posts.service';

@ApiTags('posts')
@Controller('posts')
export class PostsController {
  constructor(private posts: PostsService) {}

  @Post()
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  create(@CurrentUser() user: { sub: string }, @Body() dto: CreatePostDto) {
    return this.posts.create(user.sub, dto);
  }

  @Get(':id')
  @UseGuards(OptionalJwtAuthGuard)
  findOne(@Param('id') id: string, @CurrentUser() user?: { sub: string }) {
    return this.posts.findById(id, user?.sub);
  }
}

@ApiTags('posts')
@Controller('communities/:communityId/posts')
export class CommunityPostsController {
  constructor(private posts: PostsService) {}

  @Get()
  list(@Param('communityId') communityId: string, @Query('cursor') cursor?: string) {
    return this.posts.listByCommunity(communityId, cursor);
  }
}
