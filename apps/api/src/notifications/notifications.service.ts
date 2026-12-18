import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DeviceToken, Notification, NotificationType } from '@shuk/shared';
import { IsNull, Repository } from 'typeorm';
import { decodeCursor, encodeCursor, CursorPage } from '../common/pagination/cursor';
import { NotificationsGateway } from './notifications.gateway';
import { PushProvider } from './push.provider';

@Injectable()
export class NotificationsService {
  constructor(
    @InjectRepository(Notification) private notifications: Repository<Notification>,
    @InjectRepository(DeviceToken) private deviceTokens: Repository<DeviceToken>,
    private gateway: NotificationsGateway,
    private push: PushProvider,
  ) {}

  async create(userId: string, type: NotificationType, payload: Record<string, unknown>) {
    const row = await this.notifications.save(
      this.notifications.create({ userId, type, payload }),
    );
    this.gateway.emitToUser(userId, row);
    void this.emitUnreadCount(userId);

    const { title, body } = this.pushContent(type, payload);
    void this.push.send(userId, title, body, this.pushData(row.id, type, payload));
    return row;
  }

  async registerDevice(userId: string, token: string, platform: string) {
    const existing = await this.deviceTokens.findOne({ where: { token } });
    if (existing) {
      existing.userId = userId;
      existing.platform = platform;
      await this.deviceTokens.save(existing);
      return { registered: true };
    }
    await this.deviceTokens.save(
      this.deviceTokens.create({ userId, token, platform }),
    );
    return { registered: true };
  }

  async removeDevice(userId: string, token: string) {
    await this.deviceTokens.delete({ userId, token });
    return { removed: true };
  }

  // Human-readable copy for the OS-level notification. The in-app row carries
  // the raw payload; a lock-screen banner needs a finished sentence.
  private pushContent(
    type: NotificationType,
    p: Record<string, unknown>,
  ): { title: string; body: string } {
    const actor = typeof p.actorUsername === 'string' ? p.actorUsername : null;
    const who = actor ? `u/${actor}` : 'Someone';
    const snippet = typeof p.snippet === 'string' ? p.snippet : '';
    switch (type) {
      case NotificationType.COMMENT_REPLY:
        return {
          title: `${who} replied to your comment`,
          body: snippet || 'Open Shuk to read the reply.',
        };
      case NotificationType.POST_COMMENT: {
        const postTitle = typeof p.postTitle === 'string' ? p.postTitle : 'your post';
        return {
          title: `${who} commented on your post`,
          body: snippet ? `"${postTitle}" — ${snippet}` : `On "${postTitle}".`,
        };
      }
      case NotificationType.CONTENT_REMOVED:
        return {
          title:
            p.commentId != null
              ? 'Your comment was removed'
              : 'Your post was removed',
          body: typeof p.reason === 'string' ? p.reason : 'See Shuk for details.',
        };
      case NotificationType.BAN_APPLIED:
        return {
          title: 'You were banned from a community',
          body: typeof p.reason === 'string' ? p.reason : 'See Shuk for details.',
        };
      case NotificationType.ROOM_INVITE:
        if (p.roomRequestAccepted === true) {
          return {
            title: `${who} accepted your room request`,
            body:
              typeof p.roomName === 'string'
                ? `Room “${p.roomName}" is ready — Tap to open.`
                : 'Your room is ready.',
          };
        }
        if (p.isRoomRequest === true || typeof p.requestId === 'string') {
          return {
            title: `${who} wants to create a room with you`,
            body:
              typeof p.roomName === 'string'
                ? `"${p.roomName}" — Tap to respond.`
                : 'Tap to respond.',
          };
        }
        return {
          title: 'You were invited to a room',
          body: typeof p.roomName === 'string' ? p.roomName : 'Tap to join.',
        };
      case NotificationType.DM_MESSAGE:
        return {
          title: actor ? `New message from ${who}` : 'New direct message',
          body: snippet || 'Tap to read it.',
        };
      case NotificationType.REPORT_OUTCOME:
        return {
          title: 'Your report was resolved',
          body: typeof p.reason === 'string' ? p.reason : 'Thanks for the report.',
        };
      default:
        return { title: 'Shuk', body: 'You have a new notification.' };
    }
  }

  // FCM only accepts string values, so only primitives from the payload ride
  // along — enough for the app to deep-link on tap.
  private pushData(
    notificationId: string,
    type: NotificationType,
    p: Record<string, unknown>,
  ): Record<string, string> {
    const data: Record<string, string> = { notificationId, type };
    for (const key of [
      'postId',
      'commentId',
      'roomId',
      'conversationId',
      'invitationLink',
      'requestId',
      'roomName',
      'actorUsername',
    ] as const) {
      const value = p[key];
      if (typeof value === 'string') data[key] = value;
    }
    if (p.isRoomRequest === true) {
      data.isRoomRequest = 'true';
    }
    if (p.roomRequestAccepted === true) {
      data.roomRequestAccepted = 'true';
    }
    return data;
  }

  async pushStatus(userId: string) {
    const deviceCount = await this.deviceTokens.count({ where: { userId } });
    return {
      pushConfigured: Boolean(this.push.isReady),
      deviceCount,
    };
  }

  async list(
    userId: string,
    cursor?: string,
    unreadOnly = false,
  ): Promise<CursorPage<Notification>> {
    const decoded = decodeCursor(cursor);
    const qb = this.notifications
      .createQueryBuilder('n')
      .where('n.user_id = :userId', { userId });
    if (unreadOnly) {
      qb.andWhere('n.read_at IS NULL');
    }
    if (decoded) {
      qb.andWhere(
        '(n.created_at < :createdAt OR (n.created_at = :createdAt AND n.id < :id))',
        { createdAt: decoded.createdAt, id: decoded.id },
      );
    }
    qb.orderBy('n.created_at', 'DESC').addOrderBy('n.id', 'DESC');
    const rows = await qb.take(21).getMany();
    const hasMore = rows.length > 20;
    const data = hasMore ? rows.slice(0, 20) : rows;
    return {
      data,
      nextCursor:
        hasMore && data.length
          ? encodeCursor(data[data.length - 1].createdAt, data[data.length - 1].id)
          : null,
    };
  }

  async unreadCount(userId: string) {
    const count = await this.notifications.count({
      where: { userId, readAt: IsNull() },
    });
    return { count };
  }

  async get(userId: string, id: string) {
    const row = await this.notifications.findOne({ where: { id, userId } });
    if (!row) throw new NotFoundException('Notification not found');
    return row;
  }

  async markRead(userId: string, id: string) {
    await this.notifications.update({ id, userId }, { readAt: new Date() });
    await this.emitUnreadCount(userId);
    return { read: true };
  }

  async markAllRead(userId: string) {
    await this.notifications
      .createQueryBuilder()
      .update()
      .set({ readAt: new Date() })
      .where('user_id = :userId AND read_at IS NULL', { userId })
      .execute();
    this.gateway.emitUnreadCount?.(userId, 0);
    return { read: true };
  }

  /**
   * Clears unread notifications when the member opens or resolves the
   * underlying thread, room, or request directly without tapping the bell list.
   */
  async markReadByPayload(
    userId: string,
    type: NotificationType,
    key: 'conversationId' | 'requestId' | 'roomId' | 'postId',
    value: string,
  ): Promise<void> {
    if (!value) return;
    await this.notifications
      .createQueryBuilder()
      .update()
      .set({ readAt: new Date() })
      .where('user_id = :userId AND type = :type AND read_at IS NULL', {
        userId,
        type,
      })
      .andWhere(`payload ->> '${key}' = :value`, { value })
      .execute();
    await this.emitUnreadCount(userId);
  }

  private async emitUnreadCount(userId: string): Promise<void> {
    try {
      const { count } = await this.unreadCount(userId);
      this.gateway.emitUnreadCount?.(userId, count);
    } catch {
      // Best-effort sync; clients also reconcile via REST.
    }
  }
}
