import { NotificationType } from '@shuk/shared';
import type { Repository } from 'typeorm';
import { NotificationsService } from './notifications.service';

function makeService() {
  const qb = {
    where: jest.fn().mockReturnThis(),
    andWhere: jest.fn().mockReturnThis(),
    orderBy: jest.fn().mockReturnThis(),
    addOrderBy: jest.fn().mockReturnThis(),
    take: jest.fn().mockReturnThis(),
    getMany: jest.fn().mockResolvedValue([]),
    update: jest.fn().mockReturnThis(),
    set: jest.fn().mockReturnThis(),
    execute: jest.fn().mockResolvedValue({ affected: 2 }),
  };
  const notifications = {
    create: jest.fn((v) => ({ id: 'notif-1', ...v })),
    save: jest.fn(async (v) => v),
    count: jest.fn().mockResolvedValue(3),
    findOne: jest.fn(),
    update: jest.fn().mockResolvedValue({ affected: 1 }),
    createQueryBuilder: jest.fn(() => qb),
  };
  const deviceTokens = {
    findOne: jest.fn(),
    create: jest.fn((v) => v),
    save: jest.fn(async (v) => v),
    delete: jest.fn(),
    count: jest.fn().mockResolvedValue(1),
  };
  const gateway = {
    emitToUser: jest.fn(),
    emitUnreadCount: jest.fn(),
  };
  const push = {
    isReady: true,
    send: jest.fn().mockResolvedValue(undefined),
  };

  const service = new NotificationsService(
    notifications as unknown as Repository<any>,
    deviceTokens as unknown as Repository<any>,
    gateway as never,
    push as never,
  );
  return { service, notifications, deviceTokens, gateway, push, qb };
}

describe('NotificationsService', () => {
  it('pushes and broadcasts DM notifications with actor username', async () => {
    const { service, gateway, push } = makeService();

    await service.create('user-2', NotificationType.DM_MESSAGE, {
      conversationId: 'c1',
      actorUsername: 'alice',
    });

    expect(gateway.emitToUser).toHaveBeenCalledWith(
      'user-2',
      expect.objectContaining({ id: 'notif-1', type: NotificationType.DM_MESSAGE }),
    );
    expect(push.send).toHaveBeenCalledWith(
      'user-2',
      'New message from u/alice',
      'Tap to read it.',
      expect.objectContaining({
        notificationId: 'notif-1',
        type: NotificationType.DM_MESSAGE,
        conversationId: 'c1',
        actorUsername: 'alice',
      }),
    );
  });

  it('pushes room request acceptance notifications with roomId', async () => {
    const { service, push } = makeService();

    await service.create('user-1', NotificationType.ROOM_INVITE, {
      requestId: 'req-1',
      roomId: 'room-9',
      roomName: 'Book Club',
      actorUsername: 'ada',
      roomRequestAccepted: true,
    });

    expect(push.send).toHaveBeenCalledWith(
      'user-1',
      'u/ada accepted your room request',
      'Room “Book Club" is ready — Tap to open.',
      expect.objectContaining({
        roomId: 'room-9',
        requestId: 'req-1',
        roomRequestAccepted: 'true',
      }),
    );
  });

  it('marks notifications read by payload and syncs unread_count over socket', async () => {
    const { service, notifications, gateway, qb } = makeService();
    notifications.count.mockResolvedValue(0);

    await service.markReadByPayload(
      'user-1',
      NotificationType.DM_MESSAGE,
      'conversationId',
      'c-123',
    );

    expect(qb.where).toHaveBeenCalledWith(
      'user_id = :userId AND type = :type AND read_at IS NULL',
      { userId: 'user-1', type: NotificationType.DM_MESSAGE },
    );
    expect(qb.andWhere).toHaveBeenCalledWith(
      `payload ->> 'conversationId' = :value`,
      { value: 'c-123' },
    );
    expect(gateway.emitUnreadCount).toHaveBeenCalledWith('user-1', 0);
  });

  it('supports unreadOnly filtering on list()', async () => {
    const { service, qb } = makeService();

    await service.list('user-1', undefined, true);

    expect(qb.andWhere).toHaveBeenCalledWith('n.read_at IS NULL');
  });
});

