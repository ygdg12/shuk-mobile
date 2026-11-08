import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Comment, Post, Report, ReportStatus, ReportTargetType } from '@shuk/shared';
import { Repository } from 'typeorm';

@Injectable()
export class ReportsService {
  constructor(
    @InjectRepository(Report) private reports: Repository<Report>,
    @InjectRepository(Post) private posts: Repository<Post>,
    @InjectRepository(Comment) private comments: Repository<Comment>,
  ) {}

  async create(
    reporterId: string,
    targetType: ReportTargetType,
    targetId: string,
    reason: Report['reason'],
    details?: string,
  ) {
    const existing = await this.reports.findOne({
      where: { reporterId, targetType, targetId },
    });
    if (existing) throw new ConflictException('Already reported');

    let communityId: string | null = null;
    if (targetType === ReportTargetType.POST) {
      const post = await this.posts.findOne({ where: { id: targetId } });
      if (!post) throw new NotFoundException('Target not found');
      communityId = post.communityId;
    } else if (targetType === ReportTargetType.COMMENT) {
      const comment = await this.comments.findOne({ where: { id: targetId } });
      if (!comment) throw new NotFoundException('Target not found');
      const post = await this.posts.findOne({ where: { id: comment.postId } });
      communityId = post?.communityId ?? null;
    }

    return this.reports.save(
      this.reports.create({
        reporterId,
        targetType,
        targetId,
        reason,
        details: details ?? null,
        communityId,
        status: ReportStatus.OPEN,
      }),
    );
  }

  async listCommunityQueue(communityId: string) {
    return this.reports.find({
      where: { communityId, status: ReportStatus.OPEN },
      order: { createdAt: 'ASC' },
    });
  }
}
