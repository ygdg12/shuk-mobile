import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  Render,
  UnauthorizedException,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { randomUUID } from 'crypto';
import { Request } from 'express';
import { AdminAuditService } from './admin-audit.service';
import { AdminAdsService, AdInput } from './admin-ads.service';
import { AdminSessionGuard } from './common/admin-session.guard';
import { AdminUploadsService, StoredImage } from './admin-uploads.service';

const MAX_IMAGE_BYTES = 25 * 1024 * 1024;

function parseInput(body: Record<string, unknown>): AdInput {
  const title = String(body.title ?? '').trim();
  if (!title) throw new BadRequestException('Title is required');
  if (title.length > 140) {
    throw new BadRequestException('Title must be 140 characters or fewer');
  }

  const subtitle = String(body.subtitle ?? '').trim() || null;
  if (subtitle && subtitle.length > 1000) {
    throw new BadRequestException('Subtitle is too long');
  }

  const linkUrl = String(body.linkUrl ?? '').trim() || null;
  const durationSeconds = Math.min(
    30,
    Math.max(2, Number.parseInt(String(body.durationSeconds ?? '4'), 10) || 4),
  );
  const sortOrder = Number.parseInt(String(body.sortOrder ?? '0'), 10) || 0;
  const active = String(body.active ?? '') !== '' && String(body.active) !== 'false';

  return { title, subtitle, linkUrl, durationSeconds, sortOrder, active };
}

@Controller()
@UseGuards(AdminSessionGuard)
export class AdminAdsController {
  constructor(
    private ads: AdminAdsService,
    private uploads: AdminUploadsService,
    private audit: AdminAuditService,
  ) {}

  private requireAdmin(req: Request): string {
    const adminId = req.session.adminId;
    if (!adminId) throw new UnauthorizedException();
    return adminId;
  }

  private async storeImage(file?: Express.Multer.File): Promise<StoredImage | null> {
    if (!file) return null;
    if (!file.mimetype.startsWith('image/')) {
      throw new BadRequestException('Only image files are allowed');
    }
    if (file.size > MAX_IMAGE_BYTES) {
      throw new BadRequestException('Image is too large (max 25 MB)');
    }
    const key = `ads/${randomUUID()}`;
    return this.uploads.putImage(key, file.buffer, file.mimetype);
  }

  @Get('ads')
  @Render('ads')
  async adsPage(@Req() req: Request) {
    const ads = await this.ads.list();
    return { title: 'Ads — Shuk Admin', email: req.session.adminEmail, ads };
  }

  @Get('ads/new')
  @Render('ads-form')
  newAdPage(@Req() req: Request) {
    return {
      title: 'New ad — Shuk Admin',
      email: req.session.adminEmail,
      ad: { active: true, durationSeconds: 4, sortOrder: 0 },
    };
  }

  @Get('ads/:id/edit')
  @Render('ads-form')
  async editAdPage(@Req() req: Request, @Param('id', ParseUUIDPipe) id: string) {
    const ad = await this.ads.get(id);
    return { title: 'Edit ad — Shuk Admin', email: req.session.adminEmail, ad };
  }

  @Post('ads')
  @UseInterceptors(FileInterceptor('image'))
  async createAd(
    @Req() req: Request,
    @Body() body: Record<string, unknown>,
    @UploadedFile() file?: Express.Multer.File,
  ) {
    const adminId = this.requireAdmin(req);
    const image = await this.storeImage(file);
    const input = parseInput(body);
    const ad = await this.ads.create(input, image);
    await this.audit.record(adminId, 'ad.create', req.ip ?? null, {
      type: 'ad',
      id: ad.id,
    }, {
      before: {},
      after: { title: ad.title, active: ad.active, durationSeconds: ad.durationSeconds },
    });
    return { ok: true, id: ad.id };
  }

  @Post('ads/:id')
  @UseInterceptors(FileInterceptor('image'))
  async updateAd(
    @Req() req: Request,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: Record<string, unknown>,
    @UploadedFile() file?: Express.Multer.File,
  ) {
    const adminId = this.requireAdmin(req);
    const existing = await this.ads.get(id);
    let image: StoredImage | null = null;

    if (file) {
      image = await this.storeImage(file);
    } else if (String(body.removeImage ?? '') === '1' && existing.imageKey) {
      await this.uploads.deleteImage(existing.imageKey);
    }

    const input = parseInput(body);
    const ad = await this.ads.update(id, input, image);

    if (image && existing.imageKey) {
      await this.uploads.deleteImage(existing.imageKey);
    }

    await this.audit.record(adminId, 'ad.update', req.ip ?? null, { type: 'ad', id }, {
      before: { title: existing.title, active: existing.active },
      after: { title: ad.title, active: ad.active, durationSeconds: ad.durationSeconds },
    });
    return { ok: true, id: ad.id };
  }

  @Post('ads/:id/delete')
  async deleteAd(@Req() req: Request, @Param('id', ParseUUIDPipe) id: string) {
    const adminId = this.requireAdmin(req);
    const ad = await this.ads.remove(id);
    if (ad.imageKey) await this.uploads.deleteImage(ad.imageKey);
    await this.audit.record(adminId, 'ad.delete', req.ip ?? null, { type: 'ad', id }, {
      before: { title: ad.title },
      after: {},
    });
    return { ok: true, id };
  }
}