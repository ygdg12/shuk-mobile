import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Ad } from '@shuk/shared';
import { Repository } from 'typeorm';

@Injectable()
export class AdsService {
  constructor(
    @InjectRepository(Ad) private ads: Repository<Ad>,
  ) {}

  /** Active slides, in admin-defined order — what the home carousel renders. */
  async listActive() {
    const rows = await this.ads.find({
      where: { active: true },
      order: { sortOrder: 'ASC', createdAt: 'ASC' },
    });
    return rows.map((a) => ({
      id: a.id,
      title: a.title,
      subtitle: a.subtitle,
      imageUrl: a.imageUrl,
      linkUrl: a.linkUrl,
      durationSeconds: a.durationSeconds,
    }));
  }
}