import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsOptional, IsString, MaxLength, MinLength } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { OptionalJwtAuthGuard } from '../auth/optional-jwt.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { CommentsService } from './comments.service';

class CreateCommentDto {
  @IsString()
  @MinLength(1)
  @MaxLength(10000)
  body!: string;

  @IsOptional()
  @IsString()
  parentId?: string;
}

class UpdateCommentDto {
  @IsString()
  @MinLength(1)
  @MaxLength(10000)
  body!: string;
}

@ApiTags('comments')
@Controller('posts/:postId/comments')
export class CommentsController {
  constructor(private comments: CommentsService) {}

  @Get()
  @UseGuards(OptionalJwtAuthGuard)
  list(
    @Param('postId') postId: string,
    @Query('sort') sort?: 'top' | 'new',
    @Query('cursor') cursor?: string,
  ) {
    return this.comments.listByPost(postId, sort ?? 'top', cursor);
  }

  @Post()
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  create(
    @CurrentUser() user: { sub: string },
    @Param('postId') postId: string,
    @Body() dto: CreateCommentDto,
  ) {
    return this.comments.create(user.sub, postId, dto.body, dto.parentId);
  }

  @Patch(':commentId')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  update(
    @CurrentUser() user: { sub: string },
    @Param('commentId') commentId: string,
    @Body() dto: UpdateCommentDto,
  ) {
    return this.comments.update(user.sub, commentId, dto.body);
  }

  @Delete(':commentId')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  remove(@CurrentUser() user: { sub: string }, @Param('commentId') commentId: string) {
    return this.comments.remove(user.sub, commentId);
  }
}
