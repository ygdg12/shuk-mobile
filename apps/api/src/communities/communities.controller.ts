import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { OptionalJwtAuthGuard } from '../auth/optional-jwt.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { CommunitiesService } from './communities.service';
import {
  CreateCommunityDto,
  UpdateCommunityRulesDto,
  UpdateCommunitySettingsDto,
} from './dto/community.dto';

@ApiTags('communities')
@Controller('communities')
export class CommunitiesController {
  constructor(private communities: CommunitiesService) {}

  @Get()
  @UseGuards(OptionalJwtAuthGuard)
  list(
    @Query('cursor') cursor?: string,
    @Query('sort') sort?: 'new' | 'trending',
    @CurrentUser() user?: { sub: string },
  ) {
    return this.communities.list(cursor, sort ?? 'new', user?.sub);
  }

  @Get(':slug')
  @UseGuards(OptionalJwtAuthGuard)
  getBySlug(@Param('slug') slug: string, @CurrentUser() user?: { sub: string }) {
    return this.communities.findBySlug(slug, user?.sub);
  }

  @Post()
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  create(@CurrentUser() user: { sub: string }, @Body() dto: CreateCommunityDto) {
    return this.communities.create(user.sub, dto);
  }

  @Post('join')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  joinByInvite(
    @CurrentUser() user: { sub: string },
    @Query('token') token: string,
  ) {
    return this.communities.joinByToken(user.sub, token);
  }

  @Post(':id/join')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  join(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.communities.join(user.sub, id);
  }

  @Post(':id/invite')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  createInvite(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.communities.createInvite(user.sub, id);
  }

  @Post(':id/leave')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  leave(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.communities.leave(user.sub, id);
  }

  @Patch(':id/rules')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  updateRules(
    @CurrentUser() user: { sub: string },
    @Param('id') id: string,
    @Body() dto: UpdateCommunityRulesDto,
  ) {
    return this.communities.updateRules(user.sub, id, dto);
  }

  @Patch(':id/settings')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  updateSettings(
    @CurrentUser() user: { sub: string },
    @Param('id') id: string,
    @Body() dto: UpdateCommunitySettingsDto,
  ) {
    return this.communities.updateSettings(user.sub, id, dto);
  }
}
