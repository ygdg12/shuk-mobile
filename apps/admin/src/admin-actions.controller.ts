import {
  Controller,
  NotFoundException,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  Notification,
  NotificationType,
  Report,
  ReportStatus,
  User,
  UserStatus,
} from '@shuk/shared';
import { Request } from 'express';
import { Repository } from 'typeorm';
import { AdminAuditService } from './admin-audit.service';
import { AdminSessionGuard } from './common/admin-session.guard';

@Controller('actions')
@UseGuards(AdminSessionGuard)
export class AdminActionsController {
  constructor(
    @InjectRepository(User) private users: Repository<User>,
    @InjectRepository(Report) private reports: Repository<Report>,
    @InjectRepository(Notification) private notifications: Repository<Notification>,
    private audit: AdminAuditService,
  ) {}

  private requireAdmin(req: Request): string {
    const adminId = req.session.adminId;
    if (!adminId) throw new UnauthorizedException();
    return adminId;
  }

  @Post('users/:id/suspend')
  async suspendUser(@Req() req: Request, @Param('id', ParseUUIDPipe) id: string) {
    const adminId = this.requireAdmin(req);
    const user = await this.users.findOne({ where: { id } });
    if (!user) throw new NotFoundException('User not found');

    const before = { status: user.status };
    user.status = UserStatus.SUSPENDED;
    await this.users.save(user);

    await this.audit.record(adminId, 'user.suspend', req.ip ?? null, {
      type: 'user',
      id,
    }, { before, after: { status: user.status } });

    return { ok: true, userId: id, status: user.status };
  }

  @Post('users/:id/unsuspend')
  async unsuspendUser(@Req() req: Request, @Param('id', ParseUUIDPipe) id: string) {
    const adminId = this.requireAdmin(req);
    const user = await this.users.findOne({ where: { id } });
    if (!user) throw new NotFoundException('User not found');

    const before = { status: user.status };
    user.status = UserStatus.ACTIVE;
    await this.users.save(user);

    await this.audit.record(adminId, 'user.unsuspend', req.ip ?? null, {
      type: 'user',
      id,
    }, { before, after: { status: user.status } });

    return { ok: true, userId: id, status: user.status };
  }

  @Post('users/:id/ban')
  async banUser(@Req() req: Request, @Param('id', ParseUUIDPipe) id: string) {
    const adminId = this.requireAdmin(req);
    const user = await this.users.findOne({ where: { id } });
    if (!user) throw new NotFoundException('User not found');

    const before = { status: user.status };
    user.status = UserStatus.BANNED;
    await this.users.save(user);

    await this.audit.record(adminId, 'user.ban', req.ip ?? null, { type: 'user', id }, {
      before,
      after: { status: user.status },
    });

    return { ok: true, userId: id, status: user.status };
  }

  @Post('reports/:id/resolve')
  async resolveReport(@Req() req: Request, @Param('id', ParseUUIDPipe) id: string) {
    const adminId = this.requireAdmin(req);
    const report = await this.reports.findOne({ where: { id } });
    if (!report) throw new NotFoundException('Report not found');

    const before = { status: report.status };
    report.status = ReportStatus.RESOLVED;
    await this.reports.save(report);

    await this.notifications.save(
      this.notifications.create({
        userId: report.reporterId,
        type: NotificationType.REPORT_OUTCOME,
        payload: { reportId: id, reason: 'The reported content was reviewed and handled.' },
      }),
    );

    await this.audit.record(adminId, 'report.resolve', req.ip ?? null, {
      type: 'report',
      id,
    }, { before, after: { status: report.status } });

    return { ok: true, reportId: id, status: report.status };
  }

  @Post('reports/:id/escalate')
  async escalateReport(@Req() req: Request, @Param('id', ParseUUIDPipe) id: string) {
    const adminId = this.requireAdmin(req);
    const report = await this.reports.findOne({ where: { id } });
    if (!report) throw new NotFoundException('Report not found');

    const before = { status: report.status };
    report.status = ReportStatus.ESCALATED;
    await this.reports.save(report);

    await this.notifications.save(
      this.notifications.create({
        userId: report.reporterId,
        type: NotificationType.REPORT_OUTCOME,
        payload: { reportId: id, reason: 'The report was escalated for a follow-up review.' },
      }),
    );

    await this.audit.record(adminId, 'report.escalate', req.ip ?? null, {
      type: 'report',
      id,
    }, { before, after: { status: report.status } });

    return { ok: true, reportId: id, status: report.status };
  }
}