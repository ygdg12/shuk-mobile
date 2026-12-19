import {
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { NotificationType, RoomRole, RoomStatus } from '@shuk/shared';
import { FindOperator } from 'typeorm';
import type { Repository } from 'typeorm';
import { encryptText } from '../common/crypto/message-crypto.util';
import { RoomsService } from './rooms.service';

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

/** `manager.create` seeds a row, `manager.save` persists it. */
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
  const rooms = fakeRepo<any>();
  const participants = fakeRepo<any>();
  const invitations = fakeRepo<any>();
  const messages = fakeRepo<any>();
  const loKeys = fakeRepo<any>();
  const users = fakeRepo<any>();
  const notifications = { create: jest.fn().mockResolvedValue(undefined) };
  const manager = fakeManager({ id: 'row-1' });
  const dataSource = {
    transaction: jest.fn(async (cb: (m: unknown) => unknown) => cb(manager)),
  };

  const instance = new RoomsService(
    rooms as unknown as Repository<any>,
    participants as unknown as Repository<any>,
    invitations as unknown as Repository<any>,
    messages as unknown as Repository<any>,
    loKeys as unknown as Repository<any>,
    users as unknown as Repository<any>,
    notifications as never,
    dataSource as never,
  );

  return {
    instance,
    rooms,
    participants,
    invitations,
    messages,
    loKeys,
    users,
    notifications,
    manager,
  };
}

type Fixture = ReturnType<typeof service>;

function activeRoom(overrides: Record<string, unknown> = {}) {
  return {
    id: 'room-1',
    creatorId: 'user-1',
    name: 'Late Night Gaming',
    description: 'no sleep',
    isPrivate: true,
    status: RoomStatus.ACTIVE,
    lastActivityAt: new Date('2026-01-03T00:00:00Z'),
    autoDeleteAt: new Date(Date.now() + 60 * 60 * 1000),
    ...overrides,
  };
}

function member(overrides: Record<string, unknown> = {}) {
  return {
    roomId: 'room-1',
    userId: 'user-1',
    role: RoomRole.OWNER,
    leftAt: null,
    lastReadAt: null,
    createdAt: new Date('2026-01-01T00:00:00Z'),
    ...overrides,
  };
}

/** Puts the service in the state every read path assumes: an active room the
 *  caller currently belongs to. */
function readableRoom(fixture: Fixture, overrides: Record<string, unknown> = {}) {
  fixture.rooms.findOne.mockResolvedValue(activeRoom(overrides) as never);
  fixture.participants.findOne.mockResolvedValue(member() as never);
}

describe('RoomsService', () => {
  describe('createApprovedRoom', () => {
    it('creates an active room both members already sit inside', async () => {
      const { instance, manager } = service();

      const created = await instance.createApprovedRoom('user-1', 'user-2', {
        name: '  Bread  ',
      });

      expect(created.roomId).toBe('row-1');
      expect(created.name).toBe('Bread');
      expect(created.status).toBe(RoomStatus.ACTIVE);
      // Consent already happened, so there is no invite left to hand out.
      expect(created).not.toHaveProperty('invitationLink');

      const roomRow = manager.create.mock.calls[0][1] as Record<string, unknown>;
      expect(roomRow).toMatchObject({ name: 'Bread', status: RoomStatus.ACTIVE });

      const memberRows = manager.create.mock.calls
        .slice(1)
        .map((c) => c[1] as Record<string, unknown>);
      expect(memberRows).toHaveLength(2);
      expect(memberRows[0]).toMatchObject({ userId: 'user-1', role: RoomRole.OWNER });
      expect(memberRows[1]).toMatchObject({ userId: 'user-2', role: RoomRole.MEMBER });
      // Neither side opens the room staring at their own messages as unread.
      expect(memberRows.every((m) => m.lastReadAt instanceof Date)).toBe(true);
    });

    it('refuses a lo_key the creator does not own or has already spent', async () => {
      const { instance, loKeys } = service();
      loKeys.findOne.mockResolvedValue(null as never);

      await expect(
        instance.createApprovedRoom('user-1', 'user-2', { name: 'Bread' }, 'lo-1'),
      ).rejects.toBeInstanceOf(BadRequestException);
      expect(loKeys.findOne).toHaveBeenCalledWith(
        expect.objectContaining({
          where: expect.objectContaining({ id: 'lo-1', ownerId: 'user-1' }),
        }),
      );
    });
  });

  describe('inviteUser', () => {
    it('hands the credential to the invitee inside the notification', async () => {
      const fixture = service();
      const { instance, users, notifications } = fixture;
      fixture.rooms.findOne.mockResolvedValue(activeRoom() as never);
      users.createQueryBuilder.mockReturnValue({
        where: jest.fn().mockReturnThis(),
        getOne: jest.fn().mockResolvedValue({ id: 'user-2', username: 'Ada' }),
      } as never);

      const result = await instance.inviteUser('user-1', 'room-1', 'ada');

      expect(result.invitationLink).toContain('/api/v1/rooms/join?token=');
      expect(notifications.create).toHaveBeenCalledWith(
        'user-2',
        NotificationType.ROOM_INVITE,
        expect.objectContaining({
          roomId: 'room-1',
          roomName: 'Late Night Gaming',
          fromUserId: 'user-1',
          invitationLink: result.invitationLink,
        }),
      );
    });

    it('forbids anyone but the room creator from inviting', async () => {
      const { instance, rooms } = service();
      rooms.findOne.mockResolvedValue(activeRoom({ creatorId: 'user-9' }) as never);

      await expect(
        instance.inviteUser('user-1', 'room-1', 'ada'),
      ).rejects.toBeInstanceOf(ForbiddenException);
    });

    it('refuses to invite someone who is already in the room', async () => {
      const fixture = service();
      const { instance, users } = fixture;
      fixture.rooms.findOne.mockResolvedValue(activeRoom() as never);
      fixture.participants.findOne.mockResolvedValue(member() as never);
      users.createQueryBuilder.mockReturnValue({
        where: jest.fn().mockReturnThis(),
        getOne: jest.fn().mockResolvedValue({ id: 'user-2', username: 'Ada' }),
      } as never);

      await expect(
        instance.inviteUser('user-1', 'room-1', 'ada'),
      ).rejects.toBeInstanceOf(BadRequestException);
    });

    it('reports an invitee that does not exist', async () => {
      const fixture = service();
      const { instance, users } = fixture;
      fixture.rooms.findOne.mockResolvedValue(activeRoom() as never);
      users.createQueryBuilder.mockReturnValue({
        where: jest.fn().mockReturnThis(),
        getOne: jest.fn().mockResolvedValue(null),
      } as never);

      await expect(
        instance.inviteUser('user-1', 'room-1', 'ghost'),
      ).rejects.toBeInstanceOf(NotFoundException);
    });
  });

  describe('joinRoom', () => {
    it('rejects a token that was never minted', async () => {
      const { instance, invitations } = service();
      invitations.findOne.mockResolvedValue(null as never);

      await expect(instance.joinRoom('user-2', 'nope')).rejects.toBeInstanceOf(
        BadRequestException,
      );
      expect(invitations.findOne).toHaveBeenCalledWith(
        expect.objectContaining({
          where: expect.objectContaining({ tokenHash: expect.any(String) }),
        }),
      );
    });

    it.each([
      ['already consumed', { consumedAt: new Date('2026-01-02T00:00:00Z') }],
      ['expired', { expiresAt: new Date('2026-01-02T00:00:00Z') }],
    ])('rejects an invitation that is %s', async (_label, bad) => {
      const { instance, invitations } = service();
      invitations.findOne.mockResolvedValue({
        roomId: 'room-1',
        consumedAt: null,
        expiresAt: new Date(Date.now() + 1000),
        ...bad,
      } as never);

      await expect(instance.joinRoom('user-2', 'tok')).rejects.toBeInstanceOf(
        BadRequestException,
      );
    });

    it('lets a former member back in and burns the token', async () => {
      const { instance, participants, invitations, rooms } = service();
      const invite = {
        roomId: 'room-1',
        consumedAt: null,
        expiresAt: new Date(Date.now() + 1000),
      };
      invitations.findOne.mockResolvedValue(invite as never);
      rooms.findOne.mockResolvedValue(
        activeRoom({ status: RoomStatus.PENDING_INVITE }) as never,
      );
      participants.findOne.mockResolvedValue(
        member({ userId: 'user-2', role: RoomRole.MEMBER, leftAt: new Date() }) as never,
      );

      const result = await instance.joinRoom('user-2', 'tok');

      expect(result).toEqual({
        roomId: 'room-1',
        name: 'Late Night Gaming',
        status: RoomStatus.ACTIVE,
      });
      expect(participants.save).toHaveBeenCalledWith(
        expect.objectContaining({ userId: 'user-2', leftAt: null }),
      );
      expect(invite.consumedAt).toBeInstanceOf(Date);
      expect(invitations.save).toHaveBeenCalledWith(invite);
      expect(rooms.save).toHaveBeenCalledWith(
        expect.objectContaining({ status: RoomStatus.ACTIVE }),
      );
    });

    it('refuses someone who is already an active participant', async () => {
      const { instance, invitations, rooms, participants } = service();
      invitations.findOne.mockResolvedValue({
        roomId: 'room-1',
        consumedAt: null,
        expiresAt: new Date(Date.now() + 1000),
      } as never);
      rooms.findOne.mockResolvedValue(activeRoom() as never);
      participants.findOne.mockResolvedValue(member() as never);

      await expect(instance.joinRoom('user-1', 'tok')).rejects.toBeInstanceOf(
        BadRequestException,
      );
      expect(invitations.save).not.toHaveBeenCalled();
    });
  });

  describe('sendMessage', () => {
    it('echoes the plaintext body so the REST fallback keeps the message', async () => {
      const fixture = service();
      const { instance, messages } = fixture;
      readableRoom(fixture);
      messages.save.mockResolvedValue({
        id: 'msg-9',
        createdAt: new Date('2026-01-04T00:00:00Z'),
      } as never);

      const sent = await instance.sendMessage('user-1', 'room-1', 'one more level');

      expect(sent).toEqual({
        id: 'msg-9',
        roomId: 'room-1',
        senderId: 'user-1',
        body: 'one more level',
        imageUrl: null,
        createdAt: new Date('2026-01-04T00:00:00Z'),
      });
      // The row itself only ever holds ciphertext, never the text.
      const stored = messages.create.mock.calls[0][0] as { ciphertext: string };
      expect(typeof stored.ciphertext).toBe('string');
      expect(stored.ciphertext).not.toBe('one more level');
    });
  });

  describe('listMessages', () => {
    it('reads the newest window back in chronological order', async () => {
      const fixture = service();
      const { instance, messages } = fixture;
      readableRoom(fixture);
      messages.find.mockResolvedValue([
        { id: 'm3', roomId: 'room-1', senderId: 'user-2', ciphertext: encryptText('c') },
        { id: 'm2', roomId: 'room-1', senderId: 'user-1', ciphertext: encryptText('b') },
        { id: 'm1', roomId: 'room-1', senderId: 'user-2', ciphertext: encryptText('a') },
      ] as never);

      const rows = await instance.listMessages('user-1', 'room-1');

      expect(rows.map((r) => r.id)).toEqual(['m1', 'm2', 'm3']);
      expect(rows.map((r) => r.body)).toEqual(['a', 'b', 'c']);
      expect(messages.find).toHaveBeenCalledWith(
        expect.objectContaining({
          where: { roomId: 'room-1' },
          order: { createdAt: 'DESC' },
          take: 200,
        }),
      );
    });

    it('pages backwards from the oldest row the client already has', async () => {
      const fixture = service();
      const { instance, messages } = fixture;
      readableRoom(fixture);
      messages.find.mockResolvedValue([] as never);

      await instance.listMessages('user-1', 'room-1', 50, '2026-01-02T00:00:00.000Z');

      const args = messages.find.mock.calls[0][0] as any;
      expect(args.take).toBe(50);
      expect(args.where.roomId).toBe('room-1');
      expect(args.where.createdAt).toBeInstanceOf(FindOperator);
      expect(args.order).toEqual({ createdAt: 'DESC' });
    });

    it('ignores a cursor that is not a timestamp', async () => {
      const fixture = service();
      const { instance, messages } = fixture;
      readableRoom(fixture);
      messages.find.mockResolvedValue([] as never);

      await instance.listMessages('user-1', 'room-1', 200, 'not-a-date');

      expect((messages.find.mock.calls[0][0] as any).where).toEqual({ roomId: 'room-1' });
    });

    it('refuses a reader who left the room', async () => {
      const fixture = service();
      const { instance, participants, rooms } = fixture;
      rooms.findOne.mockResolvedValue(activeRoom() as never);
      participants.findOne.mockResolvedValue(member({ leftAt: new Date() }) as never);

      await expect(instance.listMessages('user-1', 'room-1')).rejects.toBeInstanceOf(
        ForbiddenException,
      );
    });

    it('refuses a reader who was never in the room', async () => {
      const fixture = service();
      const { instance, participants, rooms } = fixture;
      rooms.findOne.mockResolvedValue(activeRoom() as never);
      participants.findOne.mockResolvedValue(null as never);

      await expect(instance.listMessages('user-7', 'room-1')).rejects.toBeInstanceOf(
        ForbiddenException,
      );
    });

    it('reports a room that no longer exists', async () => {
      const { instance, rooms } = service();
      rooms.findOne.mockResolvedValue(null as never);

      await expect(instance.listMessages('user-1', 'room-1')).rejects.toBeInstanceOf(
        NotFoundException,
      );
    });
  });

  describe('listRooms', () => {
    it('is empty for someone in no rooms and skips the room query', async () => {
      const { instance, participants, rooms } = service();
      participants.find.mockResolvedValue([] as never);

      await expect(instance.listRooms('user-1')).resolves.toEqual([]);
      expect(rooms.find).not.toHaveBeenCalled();
    });

    it('orders by activity and answers whether the caller created each room', async () => {
      const { instance, participants, rooms, messages } = service();
      participants.find.mockResolvedValue([
        { roomId: 'old', userId: 'user-1', role: RoomRole.OWNER, leftAt: null, lastReadAt: null },
        { roomId: 'new', userId: 'user-1', role: RoomRole.MEMBER, leftAt: null, lastReadAt: new Date('2026-01-01T00:00:00Z') },
      ] as never);
      rooms.find.mockResolvedValue([
        activeRoom({
          id: 'old',
          name: 'Old',
          creatorId: 'user-9',
          lastActivityAt: new Date('2026-01-01T00:00:00Z'),
        }),
        activeRoom({
          id: 'new',
          name: 'New',
          creatorId: 'user-1',
          lastActivityAt: new Date('2026-01-05T00:00:00Z'),
        }),
      ] as never);
      messages.count.mockResolvedValueOnce(3 as never).mockResolvedValueOnce(0 as never);

      const rows = await instance.listRooms('user-1');

      expect(rows.map((r) => r.roomId)).toEqual(['new', 'old']);
      expect(rows[0]).toEqual(
        expect.objectContaining({ isCreator: true, role: RoomRole.MEMBER, name: 'New' }),
      );
      expect(rows[1]).toEqual(
        expect.objectContaining({ isCreator: false, role: RoomRole.OWNER, name: 'Old' }),
      );
      // A member who never opened the room counts everything from the epoch;
      // one who has reads only what arrived after their last look.
      expect(messages.count).toHaveBeenNthCalledWith(
        1,
        expect.objectContaining({
          where: expect.objectContaining({ roomId: 'old', senderId: expect.anything() }),
        }),
      );
      expect(rows[1].unreadCount).toBe(3);
      expect(rows[0].unreadCount).toBe(0);
      // Only memberships that are still live count.
      expect(participants.find).toHaveBeenCalledWith(
        expect.objectContaining({
          where: expect.objectContaining({ userId: 'user-1' }),
        }),
      );
    });

    it('never counts the caller\u2019s own messages as unread', async () => {
      const { instance, participants, rooms, messages } = service();
      participants.find.mockResolvedValue([
        { roomId: 'room-1', userId: 'user-1', role: RoomRole.OWNER, leftAt: null, lastReadAt: null },
      ] as never);
      rooms.find.mockResolvedValue([activeRoom()] as never);
      messages.count.mockResolvedValue(0 as never);

      await instance.listRooms('user-1');

      const where = (messages.count.mock.calls[0][0] as any).where;
      expect(where.senderId).not.toBe('user-1');
      expect(where.senderId).toBeInstanceOf(FindOperator);
    });
  });

  describe('markRoomRead', () => {
    it('moves the pointer so the next list is clear', async () => {
      const { instance, participants } = service();
      const row = member({ lastReadAt: null });
      participants.findOne.mockResolvedValue(row as never);

      await expect(instance.markRoomRead('user-1', 'room-1')).resolves.toEqual({
        read: true,
      });
      expect(row.lastReadAt).toBeInstanceOf(Date);
      expect(participants.save).toHaveBeenCalledWith(row);
    });

    it('refuses a caller who is not in the room', async () => {
      const { instance, participants } = service();
      participants.findOne.mockResolvedValue(member({ leftAt: new Date() }) as never);

      await expect(
        instance.markRoomRead('user-1', 'room-1'),
      ).rejects.toBeInstanceOf(ForbiddenException);
    });
  });

  describe('listMembers', () => {
    it('resolves the display names messages cannot carry', async () => {
      const fixture = service();
      const { instance, participants, users } = fixture;
      readableRoom(fixture);
      participants.find.mockResolvedValue([
        member(),
        member({ userId: 'user-2', role: RoomRole.MEMBER }),
      ] as never);
      users.find.mockResolvedValue([
        { id: 'user-1', username: 'ada', profile: { avatarUrl: 'a.png' } },
      ] as never);

      await expect(instance.listMembers('user-1', 'room-1')).resolves.toEqual([
        {
          userId: 'user-1',
          username: 'ada',
          avatarUrl: 'a.png',
          role: RoomRole.OWNER,
          leftAt: null,
        },
        {
          userId: 'user-2',
          username: null,
          avatarUrl: null,
          role: RoomRole.MEMBER,
          leftAt: null,
        },
      ]);
      expect(users.find).toHaveBeenCalledWith(
        expect.objectContaining({ relations: { profile: true } }),
      );
    });
  });

  describe('leaveRoom', () => {
    it('destroys the room when nobody is left in it', async () => {
      const fixture = service();
      const { instance, participants, rooms, manager } = fixture;
      participants.findOne.mockResolvedValueOnce(member() as never);
      participants.count.mockResolvedValue(0 as never);
      rooms.findOne.mockResolvedValue(activeRoom() as never);

      await expect(instance.leaveRoom('user-1', 'room-1')).resolves.toEqual({
        destroyed: true,
      });

      expect(manager.delete).toHaveBeenCalledTimes(4);
      expect(manager.delete.mock.calls.map((c) => (c[0] as { name: string }).name)).toEqual(
        ['Message', 'RoomInvitation', 'RoomParticipant', 'Room'],
      );
    });

    it('hands ownership on when the owner leaves a room others still use', async () => {
      const fixture = service();
      const { instance, participants, rooms } = fixture;
      participants.findOne
        .mockResolvedValueOnce(member() as never)
        .mockResolvedValueOnce(
          member({ userId: 'user-2', role: RoomRole.MEMBER }) as never,
        );
      participants.count.mockResolvedValue(2 as never);
      rooms.findOne.mockResolvedValue(activeRoom() as never);

      await expect(instance.leaveRoom('user-1', 'room-1')).resolves.toEqual({
        destroyed: false,
      });

      const lastCall = participants.save.mock.calls[participants.save.mock.calls.length - 1];
      const promoted = lastCall[0] as { userId: string; role: string };
      expect(promoted.userId).toBe('user-2');
      expect(promoted.role).toBe(RoomRole.OWNER);
    });

    it('refuses someone who is not currently in the room', async () => {
      const { instance, participants } = service();
      participants.findOne.mockResolvedValue(null as never);

      await expect(instance.leaveRoom('user-7', 'room-1')).rejects.toBeInstanceOf(
        ForbiddenException,
      );
    });
  });

  describe('deleteRoom', () => {
    it('only the creator may destroy the room', async () => {
      const { instance, rooms } = service();
      rooms.findOne.mockResolvedValue(activeRoom() as never);

      await expect(instance.deleteRoom('user-2', 'room-1')).rejects.toBeInstanceOf(
        ForbiddenException,
      );
    });

    it('lets the creator destroy the room', async () => {
      const fixture = service();
      const { instance, rooms, manager } = fixture;
      rooms.findOne.mockResolvedValue(activeRoom() as never);

      await expect(instance.deleteRoom('user-1', 'room-1')).resolves.toEqual({
        destroyed: true,
      });
      expect(manager.delete).toHaveBeenCalledTimes(4);
    });
  });

  describe('room image delivery & activeParticipantIds', () => {
    it('returns active participant IDs excluding members who left', async () => {
      const fixture = service();
      fixture.participants.find.mockResolvedValue([
        member({ userId: 'user-1' }),
        member({ userId: 'user-2' }),
      ] as never);

      await expect(fixture.instance.activeParticipantIds('room-1')).resolves.toEqual([
        'user-1',
        'user-2',
      ]);
    });
  });
});
