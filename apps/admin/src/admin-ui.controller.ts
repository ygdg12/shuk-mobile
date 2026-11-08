import { Controller, Get, Render, Req, Res } from '@nestjs/common';
import { Request, Response } from 'express';
import { AdminAuditService } from './admin-audit.service';
import { AdminPortalService } from './admin-portal.service';
import { AdminSessionGuard } from './common/admin-session.guard';
import { redirectPath } from './common/security.util';
import { UseGuards } from '@nestjs/common';

@Controller()
export class AdminUiController {
  constructor(
    private portal: AdminPortalService,
    private audit: AdminAuditService,
  ) {}

  @Get()
  loginPage(@Req() req: Request, @Res() res: Response) {
    if (req.session?.adminId) {
      return res.redirect(redirectPath('/dashboard'));
    }
    return res.render('login', {
      title: 'Shuk Admin',
      // Never advertise default credentials on a live deploy.
      showSeedHint: process.env.NODE_ENV !== 'production',
    });
  }

  @Get('dashboard')
  @UseGuards(AdminSessionGuard)
  @Render('dashboard')
  async dashboard(@Req() req: Request) {
    const stats = await this.portal.stats();
    return {
      title: 'Dashboard — Shuk Admin',
      email: req.session.adminEmail,
      role: req.session.adminRole,
      stats,
    };
  }

  @Get('users')
  @UseGuards(AdminSessionGuard)
  @Render('users')
  async usersPage(@Req() req: Request) {
    const users = await this.portal.listUsers();
    return { title: 'Users — Shuk Admin', email: req.session.adminEmail, users };
  }

  @Get('reports')
  @UseGuards(AdminSessionGuard)
  @Render('reports')
  async reportsPage(@Req() req: Request) {
    const reports = await this.portal.listOpenReports();
    return {
      title: 'Reports — Shuk Admin',
      email: req.session.adminEmail,
      reports,
    };
  }

  @Get('audit')
  @UseGuards(AdminSessionGuard)
  @Render('audit')
  async auditPage(@Req() req: Request) {
    const logs = await this.audit.recent();
    return { title: 'Audit log — Shuk Admin', email: req.session.adminEmail, logs };
  }

  @Get('account')
  @UseGuards(AdminSessionGuard)
  @Render('account')
  async accountPage(@Req() req: Request) {
    const account = await this.portal.adminAccount(
      req.session.adminId!,
      req.session,
    );
    return {
      title: 'Account — Shuk Admin',
      email: req.session.adminEmail,
      role: req.session.adminRole,
      account,
    };
  }
}