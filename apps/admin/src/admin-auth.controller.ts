import {
  Body,
  Controller,
  Post,
  Req,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { InjectRepository } from '@nestjs/typeorm';
import { AdminUser } from '@shuk/shared';
import * as argon2 from 'argon2';
import { Request } from 'express';
import { authenticator } from 'otplib';
import { Repository } from 'typeorm';
import { AdminAuditService } from './admin-audit.service';
import { AdminSessionGuard } from './common/admin-session.guard';

class LoginDto {
  email!: string;
  password!: string;
  totp?: string;
}

class EnableTotpDto {
  token!: string;
}

class DisableTotpDto {
  password!: string;
}

@Controller('auth')
export class AdminAuthController {
  constructor(
    @InjectRepository(AdminUser) private admins: Repository<AdminUser>,
    private audit: AdminAuditService,
  ) {}

  @Post('login')
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  async login(@Req() req: Request, @Body() dto: LoginDto) {
    const admin = await this.admins.findOne({
      where: { email: dto.email.toLowerCase() },
    });
    if (!admin || !(await argon2.verify(admin.passwordHash, dto.password))) {
      throw new UnauthorizedException('Invalid credentials');
    }

    if (admin.totpEnabled) {
      if (
        !dto.totp ||
        !admin.totpSecret ||
        !authenticator.verify({ token: dto.totp, secret: admin.totpSecret })
      ) {
        throw new UnauthorizedException('Invalid 2FA code');
      }
    }

    admin.lastLoginAt = new Date();
    await this.admins.save(admin);

    req.session.adminId = admin.id;
    req.session.adminEmail = admin.email;
    req.session.adminRole = admin.role;

    await this.audit.record(admin.id, 'auth.login', req.ip ?? null);

    return { ok: true, role: admin.role, email: admin.email };
  }

  @Post('logout')
  async logout(@Req() req: Request) {
    const adminId = req.session.adminId;
    if (adminId) {
      await this.audit.record(adminId, 'auth.logout', req.ip ?? null);
    }
    req.session.destroy(() => undefined);
    return { ok: true };
  }

  @Post('2fa/setup')
  @UseGuards(AdminSessionGuard)
  async setup2fa(@Req() req: Request) {
    const admin = await this.admins.findOne({ where: { id: req.session.adminId } });
    if (!admin) throw new UnauthorizedException();
    if (admin.totpEnabled) {
      return { enabled: true };
    }
    const secret = authenticator.generateSecret();
    const issuer =
      process.env.ADMIN_TOTP_ISSUER ?? 'Shuk Admin';
    req.session.totpPendingSecret = secret;
    return {
      enabled: false,
      secret,
      otpauthUrl: authenticator.keyuri(admin.email, issuer, secret),
    };
  }

  @Post('2fa/enable')
  @UseGuards(AdminSessionGuard)
  async enable2fa(@Req() req: Request, @Body() dto: EnableTotpDto) {
    const secret = req.session.totpPendingSecret;
    if (!secret) throw new UnauthorizedException('Run 2FA setup first');
    if (!authenticator.verify({ token: dto.token, secret })) {
      throw new UnauthorizedException('Invalid 2FA code');
    }
    const admin = await this.admins.findOne({ where: { id: req.session.adminId } });
    if (!admin) throw new UnauthorizedException();
    admin.totpSecret = secret;
    admin.totpEnabled = true;
    await this.admins.save(admin);
    req.session.totpPendingSecret = undefined;
    await this.audit.record(admin.id, 'auth.2fa_enable', req.ip ?? null);
    return { ok: true, enabled: true };
  }

  @Post('2fa/disable')
  @UseGuards(AdminSessionGuard)
  async disable2fa(@Req() req: Request, @Body() dto: DisableTotpDto) {
    const admin = await this.admins.findOne({ where: { id: req.session.adminId } });
    if (!admin) throw new UnauthorizedException();
    if (!(await argon2.verify(admin.passwordHash, dto.password))) {
      throw new UnauthorizedException('Invalid password');
    }
    admin.totpSecret = null;
    admin.totpEnabled = false;
    await this.admins.save(admin);
    await this.audit.record(admin.id, 'auth.2fa_disable', req.ip ?? null);
    return { ok: true, enabled: false };
  }
}