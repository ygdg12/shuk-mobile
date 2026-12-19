import {
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { Conversation, NotificationType } from '@shuk/shared';
import { FindOperator } from 'typeorm';
import type { Repository } from 'typeorm';
import { encryptText } from '../common/crypto/message-crypto.util';
import { DmsService } from './dms.service';

function fakeRepo<T extends object>(): jest.Mocked<Repository<T>> {
  return {
    findOne: jest.fn(),
    find: jest.fn(),
    count: jest.fn(),
    create: jest.fn((value) => value),
    save: jest.fn(async (value) => value),
    update: jest.fn(),
    delete: jest.fn(),
    createQueryBuilder: jest.fn(),
  } as unknown as jest.Mocked<Repository<T>>;
}

function fakeManager(seed: Record<string, unknown> = {}) {
  return {
    create: jest.fn((_type: unknown, data: Record<string, unknown>) => ({
      ...seed,
      ...data,
    })),
    save: jest.fn(async (value: unknown) => value),
    delete: jest.fn(),
  };
}

function service() {
  const conversations = fakeRepo<any>();
  const messages = fakeRepo<any>();
  const users = fakeRepo<any>();
  const blocks = fakeRepo<any>();
  const notifications = {
    create: jest.fn().mockResolvedValue(undefined),
    markReadByPayload: jest.fn().mockResolvedValue(undefined),
  };
  const manager = fakeManager({
    id: 'msg-1',
    createdAt: new Date('2026-01-04T00:00:00Z'),
  });
  const dataSource = {
    transaction: jest.fn(async (cb: (m: unknown) => unknown) => cb(manager)),
  };

  const instance = new DmsService(
    conversations as unknown as Repository<any>,
    messages as unknown as Repository<any>,
    users as unknown as Repository<any>,
    blocks as unknown as Repository<any>,
    notifications as never,
    dataSource as never,
  );

  return {
    instance,
    conversations,
    messages,
    users,
    blocks,
    notifications,
    manager,
    dataSource,
  };
}

type Fixture = ReturnType<typeof service>;

function conversation(overrides: Record<string, unknown> = {}) {
  return {
    id: 'convo-1',
    user1Id: 'user-1',
    user2Id: 'user-2',
    lastMessageAt: new Date('2026-01-03T00:00:00Z'),
    createdAt: new Date('2026-01-01T00:00:00Z'),
    ...overrides,
  };
}

function otherUser(overrides: Record<string, unknown> = {}) {
  return {
    id: 'user-2',
    username: 'Ada',
    profile: { avatarUrl: 'a.png' },
    ...overrides,
  };
}

/** Every read/write path starts the same way: the caller is in the
 *  conversation and neither side has blocked the other. */
function readable(fixture: Fixture, convo: Record<string, unknown> = conversation()) {
  fixture.conversations.findOne.mockResolvedValue(convo as never);
  fixture.blocks.findOne.mockResolvedValue(null as never);
}

function userLookup(fixture: Fixture, other: Record<string, unknown> | null = otherUser()) {
  fixture.users.createQueryBuilder.mockReturnValue({
    where: jest.fn().mockReturnThis(),
    getOne: jest.fn().mockResolvedValue(other),
  } as never);
}

describe('DmsService', () => {
  describe('findOrCreateConversation', () => {
    it('creates the pair once and shapes it for the starter', async () => {
      const fixture = service();
      const { instance, conversations, users } = fixture;
      userLookup(fixture);
      conversations.findOne.mockResolvedValue(null as never);
      conversations.save.mockResolvedValue(conversation() as never);
      users.findOne.mockResolvedValue(otherUser() as never);

      const result = await instance.findOrCreateConversation('user-1', 'ada');

      expect(result).toEqual({
        id: 'convo-1',
        type: 'dm',
        peer: { id: 'user-2', username: 'Ada', avatarUrl: 'a.png' },
        lastMessageAt: expect.any(Date),
        createdAt: expect.any(Date),
      });
      // The pair is normalised so both sides address the same row.
      expect(conversations.create).toHaveBeenCalledWith(
        expect.objectContaining({ user1Id: 'user-1', user2Id: 'user-2' }),
      );
    });

    it('reuses an existing conversation instead of opening a second one', async () => {
      const fixture = service();
      const { instance, conversations, users } = fixture;
      userLookup(fixture);
      conversations.findOne.mockResolvedValue(conversation() as never);
      users.findOne.mockResolvedValue(otherUser() as never);

      const result = await instance.findOrCreateConversation('user-1', 'ada');

      expect(result.id).toBe('convo-1');
      expect(conversations.save).not.toHaveBeenCalled();
    });

    it('refuses to message yourself', async () => {
      const fixture = service();
      const { instance } = fixture;
      userLookup(fixture, otherUser({ id: 'user-1', username: 'ada' }));

      await expect(
        instance.findOrCreateConversation('user-1', 'ada'),
      ).rejects.toBeInstanceOf(BadRequestException);
    });

    it('reports a username nobody answers to', async () => {
      const fixture = service();
      const { instance } = fixture;
      userLookup(fixture, null);

      await expect(
        instance.findOrCreateConversation('user-1', 'ghost'),
      ).rejects.toBeInstanceOf(NotFoundException);
    });

    it('refuses when either side has blocked the other', async () => {
      const fixture = service();
      const { instance } = fixture;
      userLookup(fixture);
      fixture.blocks.findOne.mockResolvedValue({ blockerId: 'user-2' } as never);

      await expect(
        instance.findOrCreateConversation('user-1', 'ada'),
      ).rejects.toBeInstanceOf(ForbiddenException);
    });
  });

  describe('listConversations', () => {
    it('orders by the most recent message, empty threads last', async () => {
      const fixture = service();
      const { instance, conversations, users, messages } = fixture;
      conversations.createQueryBuilder.mockReturnValue({
        where: jest.fn().mockReturnThis(),
        orderBy: jest.fn().mockReturnThis(),
        addOrderBy: jest.fn().mockReturnThis(),
        getMany: jest.fn().mockResolvedValue([
          conversation({ id: 'quiet', lastMessageAt: null }),
          conversation({
            id: 'stale',
            user2Id: 'user-3',
            lastMessageAt: new Date('2026-01-02T00:00:00Z'),
          }),
          conversation({
            id: 'fresh',
            lastMessageAt: new Date('2026-01-05T00:00:00Z'),
          }),
        ]),
      } as never);
      users.findOne.mockImplementation(async ({ where }: any) => ({
        ...otherUser({ id: where.id }),
        username: `peer-${where.id}`,
      }) as never);
      messages.count
        .mockResolvedValueOnce(0 as never)
        .mockResolvedValueOnce(4 as never)
        .mockResolvedValueOnce(1 as never);

      const rows = await instance.listConversations('user-1');

      expect(rows.map((r) => r.id)).toEqual(['fresh', 'stale', 'quiet']);
      expect(rows.map((r) => r.unreadCount)).toEqual([1, 4, 0]);
      // Unread means "written by the peer and still not read by me".
      expect((messages.count.mock.calls[0][0] as any).where).toEqual(
        expect.objectContaining({
          conversationId: 'quiet',
          senderId: expect.anything(),
          readAt: expect.anything(),
        }),
      );
      expect((messages.count.mock.calls[0][0] as any).where.senderId).not.toBe('user-1');
      expect(conversations.createQueryBuilder).toHaveBeenCalled();
    });
  });

  describe('listMessages', () => {
    it('reads the newest window back in chronological order', async () => {
      const fixture = service();
      const { instance, messages } = fixture;
      readable(fixture);
      messages.find.mockResolvedValue([
        {
          id: 'm3',
          conversationId: 'convo-1',
          senderId: 'user-2',
          ciphertext: encryptText('c'),
          readAt: null,
        },
        {
          id: 'm2',
          conversationId: 'convo-1',
          senderId: 'user-1',
          ciphertext: encryptText('b'),
          readAt: null,
        },
        {
          id: 'm1',
          conversationId: 'convo-1',
          senderId: 'user-2',
          ciphertext: encryptText('a'),
          readAt: new Date('2026-01-02T00:00:00Z'),
        },
      ] as never);

      const rows = await instance.listMessages('user-1', 'convo-1');

      expect(rows.map((r) => r.id)).toEqual(['m1', 'm2', 'm3']);
      expect(rows.map((r) => r.body)).toEqual(['a', 'b', 'c']);
      expect(messages.find).toHaveBeenCalledWith(
        expect.objectContaining({
          where: { conversationId: 'convo-1' },
          order: { createdAt: 'DESC' },
          take: 50,
        }),
      );
    });

    it('pages backwards from the oldest row the client already has', async () => {
      const fixture = service();
      const { instance, messages } = fixture;
      readable(fixture);
      messages.find.mockResolvedValue([] as never);

      await instance.listMessages(
        'user-1',
        'convo-1',
        25,
        '2026-01-02T00:00:00.000Z',
      );

      const args = messages.find.mock.calls[0][0] as any;
      expect(args.take).toBe(25);
      expect(args.where.conversationId).toBe('convo-1');
      expect(args.where.createdAt).toBeInstanceOf(FindOperator);
    });

    it('refuses a reader who is not in the conversation', async () => {
      const fixture = service();
      const { instance } = fixture;
      readable(fixture, conversation({ user1Id: 'user-8', user2Id: 'user-9' }));

      await expect(
        instance.listMessages('user-1', 'convo-1'),
      ).rejects.toBeInstanceOf(ForbiddenException);
    });

    it('refuses when the pair has blocked each other', async () => {
      const fixture = service();
      const { instance } = fixture;
      readable(fixture);
      fixture.blocks.findOne.mockResolvedValue({ blockerId: 'user-2' } as never);

      await expect(
        instance.listMessages('user-1', 'convo-1'),
      ).rejects.toBeInstanceOf(ForbiddenException);
    });

    it('reports a conversation that no longer exists', async () => {
      const fixture = service();
      const { instance } = fixture;
      fixture.conversations.findOne.mockResolvedValue(null as never);

      await expect(
        instance.listMessages('user-1', 'convo-1'),
      ).rejects.toBeInstanceOf(NotFoundException);
    });
  });

  describe('sendMessage', () => {
    it('stores ciphertext, moves the thread to the top, and notifies the peer', async () => {
      const fixture = service();
      const { instance, notifications, manager } = fixture;
      const convo = conversation();
      readable(fixture, convo);

      const sent = await instance.sendMessage('user-1', 'convo-1', 'on my way');

      expect(sent).toEqual({
        id: 'msg-1',
        conversationId: 'convo-1',
        senderId: 'user-1',
        body: 'on my way',
        imageUrl: null,
        readAt: null,
        createdAt: new Date('2026-01-04T00:00:00Z'),
      });

      const stored = manager.create.mock.calls[0][1] as { ciphertext: string };
      expect(stored.ciphertext).not.toBe('on my way');
      // The peer is the one who gets pinged, never the sender.
      expect(notifications.create).toHaveBeenCalledWith(
        'user-2',
        NotificationType.DM_MESSAGE,
        expect.objectContaining({
          conversationId: 'convo-1',
          fromUserId: 'user-1',
          messageId: 'msg-1',
          snippet: 'on my way',
        }),
      );
      // Written inside one transaction: message row and thread bump together.
      expect(fixture.dataSource.transaction).toHaveBeenCalledTimes(1);
      expect(manager.save).toHaveBeenCalledWith(Conversation, convo);
      expect(convo.lastMessageAt).toEqual(new Date('2026-01-04T00:00:00Z'));
    });

    it('refuses someone who is not in the conversation', async () => {
      const fixture = service();
      const { instance } = fixture;
      readable(fixture, conversation({ user1Id: 'user-8', user2Id: 'user-9' }));

      await expect(
        instance.sendMessage('user-1', 'convo-1', 'hello'),
      ).rejects.toBeInstanceOf(ForbiddenException);
    });
  });

  describe('markRead', () => {
    it('stamps only the peer-authored messages that were still unread', async () => {
      const fixture = service();
      const { instance, messages } = fixture;
      readable(fixture);
      const execute = jest.fn().mockResolvedValue(undefined);
      messages.createQueryBuilder.mockReturnValue({
        update: jest.fn().mockReturnThis(),
        set: jest.fn().mockReturnThis(),
        where: jest.fn().mockReturnThis(),
        execute,
      } as never);

      await expect(instance.markRead('user-1', 'convo-1')).resolves.toEqual({
        read: true,
      });
      expect(fixture.notifications.markReadByPayload).toHaveBeenCalledWith(
        'user-1',
        NotificationType.DM_MESSAGE,
        'conversationId',
        'convo-1',
      );

      const qb = messages.createQueryBuilder.mock.results[0].value;
      expect(qb.set).toHaveBeenCalledWith({ readAt: expect.any(Date) });
      expect(qb.where).toHaveBeenCalledWith(
        expect.stringContaining('sender_id != :userId'),
        expect.objectContaining({ conversationId: 'convo-1', userId: 'user-1' }),
      );
      expect(execute).toHaveBeenCalledTimes(1);
    });

    it('refuses a caller outside the conversation', async () => {
      const fixture = service();
      const { instance } = fixture;
      readable(fixture, conversation({ user1Id: 'user-8', user2Id: 'user-9' }));

      await expect(instance.markRead('user-1', 'convo-1')).rejects.toBeInstanceOf(
        ForbiddenException,
      );
    });
  });

  describe('sendMessage image delivery & participant lookup', () => {
    it('returns imageUrl on image-only messages and pings with image snippet', async () => {
      const fixture = service();
      const { instance, notifications, manager } = fixture;
      const convo = conversation();
      readable(fixture, convo);
      fixture.users.findOne.mockResolvedValue({ id: 'user-1', username: 'alice' } as never);

      const saved = await instance.sendMessage(
        'user-1',
        'convo-1',
        '',
        'https://res.cloudinary.com/demo/image/upload/chat/img-1',
      );

      expect(saved.imageUrl).toBe('https://res.cloudinary.com/demo/image/upload/chat/img-1');
      expect(manager.create).toHaveBeenCalledWith(
        expect.anything(),
        expect.objectContaining({
          imageUrl: 'https://res.cloudinary.com/demo/image/upload/chat/img-1',
        }),
      );
      expect(notifications.create).toHaveBeenCalledWith(
        'user-2',
        NotificationType.DM_MESSAGE,
        expect.objectContaining({
          actorUsername: 'alice',
          snippet: 'Sent an image',
        }),
      );
    });

    it('returns both participant IDs for gateway broadcast fan-out', async () => {
      const fixture = service();
      fixture.conversations.findOne.mockResolvedValue(conversation() as never);
      await expect(fixture.instance.participantIds('convo-1')).resolves.toEqual([
        'user-1',
        'user-2',
      ]);
    });
  });
});
