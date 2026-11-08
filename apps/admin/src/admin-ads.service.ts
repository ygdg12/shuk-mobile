import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Ad } from '@shuk/shared';
import { Repository } from 'typeorm';

export interface AdInput {
  title: string;
  subtitle?: string | null;
  linkUrl?: string | null;
  durationSeconds: number;
  sortOrder: number;
  active: boolean;
}

@Injectable()
export class AdminAdsService {
  constructor(@InjectRepository(Ad) private ads: Repository<Ad>) {}

  list() {
    return this.ads.find({
      order: { sortOrder: 'ASC', createdAt: 'ASC' },
    });
  }

  async get(id: string) {
    const ad = await this.ads.findOne({ where: { id } });
    if (!ad) throw new NotFoundException('Ad not found');
    return ad;
  }

  async create(input: AdInput, image: { key: string; url: string } | null) {
    return this.ads.save(
      this.ads.create({
        title: input.title,
        subtitle: input.subtitle ?? null,
        linkUrl: input.linkUrl ?? null,
        durationSeconds: input.durationSeconds,
        sortOrder: input.sortOrder,
        active: input.active,
        imageKey: image?.key ?? null,
        imageUrl: image?.url ?? null,
      }),
    );
  }

  async update(
    id: string,
    input: AdInput,
    image: { key: string; url: string } | null,
  ) {
    const ad = await this.get(id);
    if (image) {
      ad.imageKey = image.key;
      ad.imageUrl = image.url;
    }
    ad.title = input.title;
    ad.subtitle = input.subtitle ?? null;
    ad.linkUrl = input.linkUrl ?? null;
    ad.durationSeconds = input.durationSeconds;
    ad.sortOrder = input.sortOrder;
    ad.active = input.active;
    return this.ads.save(ad);
  }

  async remove(id: string) {
    const ad = await this.get(id);
    await this.ads.delete({ id });
    return ad;
  }
}