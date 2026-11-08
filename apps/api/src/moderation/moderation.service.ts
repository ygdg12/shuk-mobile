import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  Comment,
  CommunityBan,
  CommunityMember,
  CommunityMemberRole,
  ModerationAction,
  NotificationType,
  Post,
  PostStatus,
  Report,
  ReportStatus,
} from '@shuk/shared';
import { Repository } from 'typeorm';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class ModerationService {
  constructor(
    @InjectRepository(Post) private posts: Repository<Post>,
    @InjectRepository(Comment) private comments: Repository<Comment>,
    @InjectRepository(CommunityMember) private members: Repository<CommunityMember>,
    @InjectRepository(CommunityBan) private bans: Repository<CommunityBan>,
    @InjectRepository(ModerationAction) private actions: Repository<ModerationAction>,
    @InjectRepository(Report) private reports: Repository<Report>,
    private notifications: NotificationsService,
  ) {}

  async removePost(moderatorId: string, communityId: string, postId: string, reason?: string) {
    await this.assertMod(moderatorId, communityId);
    const post = await this.posts.findOne({ where: { id: postId, communityId } });
    if (!post) throw new NotFoundException('Post not found');
    post.status = PostStatus.REMOVED;
    post.removedAt = new Date();
    await this.posts.save(post);
    await this.log(moderatorId, communityId, 'remove_post', 'post', postId, reason);
    await this.notifications.create(post.authorId, NotificationType.CONTENT_REMOVED, {
      postId,
      reason,
    });
    return { removed: true };
  }

  async removeComment(
    moderatorId: string,
    communityId: string,
    commentId: string,
    reason?: string,
  ) {
    await this.assertMod(moderatorId, communityId);
    const comment = await this.comments.findOne({ where: { id: commentId } });
    if (!comment) throw new NotFoundException('Comment not found');
    comment.body = '[removed]';
    comment.deletedAt = new Date();
    await this.comments.save(comment);
    await this.log(moderatorId, communityId, 'remove_comment', 'comment', commentId, reason);
    await this.notifications.create(comment.authorId, NotificationType.CONTENT_REMOVED, {
      commentId,
      reason,
    });
    return { removed: true };
  }

  async banUser(
    moderatorId: string,
    communityId: string,
    userId: string,
    reason?: string,
    expiresAt?: Date,
  ) {
    await this.assertMod(moderatorId, communityId);
    await this.bans.save(
      this.bans.create({ communityId, userId, reason: reason ?? null, bannedById: moderatorId, expiresAt: expiresAt ?? null }),
    );
    await this.log(moderatorId, communityId, 'ban_user', 'user', userId, reason);
    await this.notifications.create(userId, NotificationType.BAN_APPLIED, { communityId, reason });
    return { banned: true };
  }

  async resolveReport(moderatorId: string, reportId: string) {
    const report = await this.reports.findOne({ where: { id: reportId } });
    if (!report || !report.communityId) throw new NotFoundException('Report not found');
    await this.assertMod(moderatorId, report.communityId);
    report.status = ReportStatus.RESOLVED;
    await this.reports.save(report);
    return { resolved: true };
  }

  private async assertMod(userId: string, communityId: string) {
    const m = await this.members.findOne({ where: { userId, communityId } });
    if (!m || (m.role !== CommunityMemberRole.MODERATOR && m.role !== CommunityMemberRole.LEAD)) {
      throw new ForbiddenException('Moderator access required');
    }
  }

  private async log(
    moderatorId: string,
    communityId: string,
    action: string,
    targetType: string,
    targetId: string,
    reason?: string,
  ) {
    await this.actions.save(
      this.actions.create({ moderatorId, communityId, action, targetType, targetId, reason: reason ?? null }),
    );
  }
}
