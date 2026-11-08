import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Comment, Post, Vote, VoteTargetType, VoteValue } from '@shuk/shared';
import { DataSource, Repository } from 'typeorm';

@Injectable()
export class VotesService {
  constructor(
    @InjectRepository(Vote) private votes: Repository<Vote>,
    @InjectRepository(Post) private posts: Repository<Post>,
    @InjectRepository(Comment) private comments: Repository<Comment>,
    private dataSource: DataSource,
  ) {}

  async cast(userId: string, targetType: VoteTargetType, targetId: string, value: VoteValue) {
    if (value !== VoteValue.UP && value !== VoteValue.DOWN) {
      throw new BadRequestException('Invalid vote value');
    }
    await this.assertTargetExists(targetType, targetId);

    return this.dataSource.transaction(async (manager) => {
      const existing = await manager.findOne(Vote, {
        where: { userId, targetType, targetId },
      });
      let delta = value;
      if (existing) {
        if (existing.value === value) {
          await manager.remove(existing);
          delta = -value;
        } else {
          existing.value = value;
          await manager.save(existing);
          delta = value * 2;
        }
      } else {
        await manager.save(
          manager.create(Vote, { userId, targetType, targetId, value }),
        );
      }
      if (targetType === VoteTargetType.POST) {
        await manager.increment(Post, { id: targetId }, 'voteScore', delta);
      } else {
        await manager.increment(Comment, { id: targetId }, 'voteScore', delta);
      }
      return { targetType, targetId, value: existing?.value === value ? 0 : value };
    });
  }

  private async assertTargetExists(type: VoteTargetType, id: string) {
    if (type === VoteTargetType.POST) {
      if (!(await this.posts.findOne({ where: { id } }))) {
        throw new NotFoundException('Post not found');
      }
    } else if (!(await this.comments.findOne({ where: { id } }))) {
      throw new NotFoundException('Comment not found');
    }
  }
}
