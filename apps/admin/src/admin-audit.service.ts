import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { AdminAuditLog } from '@shuk/shared';
import { Repository } from 'typeorm';

@Injectable()
export class AdminAuditService {
  constructor(
    @InjectRepository(AdminAuditLog) private audit: Repository<AdminAuditLog>,
  ) {}

  async record(
    adminUserId: string,
    action: string,
    ip: string | null,
    target?: { type: string; id: string },
    diff?: { before?: Record<string, unknown>; after?: Record<string, unknown> },
  ) {
    await this.audit.save(
      this.audit.create({
        adminUserId,
        action,
        ipAddress: ip,
        targetType: target?.type ?? null,
        targetId: target?.id ?? null,
        before: diff?.before ?? null,
        after: diff?.after ?? null,
      }),
    );
  }

  async recent(limit = 50) {
    return this.audit.find({
      order: { createdAt: 'DESC' },
      take: limit,
    });
  }
}
