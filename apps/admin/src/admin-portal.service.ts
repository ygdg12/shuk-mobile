import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  AdminUser,
  Report,
  ReportStatus,
  User,
} from '@shuk/shared';
import { SessionData } from 'express-session';
import { Repository } from 'typeorm';

@Injectable()
export class AdminPortalService {
  constructor(
    @InjectRepository(User) private users: Repository<User>,
    @InjectRepository(Report) private reports: Repository<Report>,
    @InjectRepository(AdminUser) private admins: Repository<AdminUser>,
  ) {}

  listUsers(limit = 50) {
    return this.users.find({
      order: { createdAt: 'DESC' },
      take: limit,
      select: ['id', 'email', 'username', 'status', 'createdAt'],
    });
  }

  listOpenReports(limit = 50) {
    return this.reports.find({
      where: { status: ReportStatus.OPEN },
      order: { createdAt: 'DESC' },
      take: limit,
    });
  }

  async adminAccount(adminId: string, session?: SessionData) {
    const row = await this.admins.findOne({ where: { id: adminId } });
    if (!row) return null;
    return {
      email: row.email,
      role: row.role,
      totpEnabled: row.totpEnabled,
      totpPendingSecret: row.totpEnabled ? null : (session?.totpPendingSecret ?? null),
      lastLoginAt: row.lastLoginAt,
    };
  }

  /** Live counters for the dashboard. */
  async stats() {
    const [users, openReports] = await Promise.all([
      this.users.count(),
      this.reports.count({ where: { status: ReportStatus.OPEN } }),
    ]);
    return { users, openReports, generatedAt: new Date() };
  }
}