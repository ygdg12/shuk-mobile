import {
  Controller,
  Delete,
  NotFoundException,
  Param,
  Post as HttpPost,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { InjectRepository } from '@nestjs/typeorm';
import { HiddenPost, Post, SavedPost } from '@shuk/shared';
import { Repository } from 'typeorm';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';

@ApiTags('posts')
@Controller('posts/:postId')
export class PostActionsController {
  constructor(
    @InjectRepository(SavedPost) private saved: Repository<SavedPost>,
    @InjectRepository(HiddenPost) private hidden: Repository<HiddenPost>,
    @InjectRepository(Post) private posts: Repository<Post>,
  ) {}

  /**
   * Save/hide rows are keyed by post id but nothing enforced that the post
   * existed, so these endpoints would happily record an orphan that can never
   * be shown again.
   */
  private async assertPostExists(postId: string): Promise<void> {
    const exists = await this.posts.exist({ where: { id: postId } });
    if (!exists) throw new NotFoundException('Post not found');
  }

  @HttpPost('save')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  async save(@CurrentUser() user: { sub: string }, @Param('postId') postId: string) {
    await this.assertPostExists(postId);
    const existing = await this.saved.findOne({ where: { userId: user.sub, postId } });
    if (!existing) {
      await this.saved.save(this.saved.create({ userId: user.sub, postId }));
    }
    return { saved: true };
  }

  @Delete('save')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  async unsave(@CurrentUser() user: { sub: string }, @Param('postId') postId: string) {
    await this.saved.delete({ userId: user.sub, postId });
    return { saved: false };
  }

  @HttpPost('hide')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  async hide(@CurrentUser() user: { sub: string }, @Param('postId') postId: string) {
    await this.assertPostExists(postId);
    const existing = await this.hidden.findOne({ where: { userId: user.sub, postId } });
    if (!existing) {
      await this.hidden.save(this.hidden.create({ userId: user.sub, postId }));
    }
    return { hidden: true };
  }

  /**
   * Hiding is reversible. Without this the action was one-way: a mistaken hide
   * removed the post from the user's own feed with no way to bring it back.
   */
  @Delete('hide')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  async unhide(@CurrentUser() user: { sub: string }, @Param('postId') postId: string) {
    await this.hidden.delete({ userId: user.sub, postId });
    return { hidden: false };
  }
}
