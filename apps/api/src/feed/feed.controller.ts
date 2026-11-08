import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { ApiTags } from '@nestjs/swagger';
import { OptionalJwtAuthGuard } from '../auth/optional-jwt.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { FeedKind, FeedService } from './feed.service';

@ApiTags('feed')
@Controller('feed')
export class FeedController {
  constructor(private feed: FeedService) {}

  @Get()
  @UseGuards(OptionalJwtAuthGuard)
  list(
    @Query('kind') kind: FeedKind = 'popular',
    @Query('cursor') cursor?: string,
    @CurrentUser() user?: { sub: string },
  ) {
    const k = kind === 'home' || kind === 'new' ? kind : 'popular';
    return this.feed.getFeed(k, user?.sub, cursor);
  }
}
