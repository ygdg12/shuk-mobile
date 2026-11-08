import { Body, Controller, Param, Patch, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsOptional, IsString, IsUUID } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { ModerationService } from './moderation.service';

class RemoveDto {
  @IsOptional()
  @IsString()
  reason?: string;
}

class BanDto {
  @IsUUID()
  userId!: string;

  @IsOptional()
  @IsString()
  reason?: string;
}

@ApiTags('moderation')
@Controller('communities/:communityId/moderation')
export class ModerationController {
  constructor(private moderation: ModerationService) {}

  @Post('posts/:postId/remove')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  removePost(
    @CurrentUser() user: { sub: string },
    @Param('communityId') communityId: string,
    @Param('postId') postId: string,
    @Body() dto: RemoveDto,
  ) {
    return this.moderation.removePost(user.sub, communityId, postId, dto.reason);
  }

  @Post('comments/:commentId/remove')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  removeComment(
    @CurrentUser() user: { sub: string },
    @Param('communityId') communityId: string,
    @Param('commentId') commentId: string,
    @Body() dto: RemoveDto,
  ) {
    return this.moderation.removeComment(user.sub, communityId, commentId, dto.reason);
  }

  @Post('ban')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  ban(
    @CurrentUser() user: { sub: string },
    @Param('communityId') communityId: string,
    @Body() dto: BanDto,
  ) {
    return this.moderation.banUser(user.sub, communityId, dto.userId, dto.reason);
  }

  @Patch('reports/:reportId/resolve')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  resolve(
    @CurrentUser() user: { sub: string },
    @Param('reportId') reportId: string,
  ) {
    return this.moderation.resolveReport(user.sub, reportId);
  }
}
