import {
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { NotificationType, RoomRequestStatus, RoomStatus } from '@shuk/shared';
import type { Repository } from 'typeorm';
import { RoomRequestsService } from './room-requests.service';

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

function service() {
  const requests = fakeRepo<any>();
  const users = fakeRepo<any>();
  const blocks = fakeRepo<any>();
  const loKeys = fakeRepo<any>();
  const rooms = { createApprovedRoom: jest.fn() };
  const gateway = { emitToUser: jest.fn() };
  const notifications = { create: jest.fn() };

  const instance = new RoomRequestsService(
    requests as unknown as Repository<any>,
    users as unknown as Repository<any>,
    blocks as unknown as Repository<any>,
    loKeys as unknown as Repository<any>,
    rooms as never,
    gateway as never,
    notifications as never,
  );

  return { instance, requests, users, blocks, loKeys, rooms, gateway, notifications };
}

type Fixture = ReturnType<typeof service>;

function pendingRequest(overrides: Record<string, unknown> = {}) {
  return {
    id: 'req-1',
    requesterId: 'user-1',
    inviteeId: 'user-2',
    name: 'Late Night Gaming',
    description: null,
    isPrivate: true,
    loKeyId: null,
    status: RoomRequestStatus.PENDING,
    resolvedAt: null,
    createdAt: new Date('2026-01-01T00:00:00Z'),
    ...overrides,
  };
}

/** Makes `create`'s invitee lookup succeed with a member other than the caller. */
function resolvesInvitee(fixture: Fixture, user: Record<string, unknown>) {
  fixture.users.createQueryBuilder.mockReturnValue({
    where: jest.fn().mockReturnThis(),
    getOne: jest.fn().mockResolvedValue(user),
  } as never);
  // Both ends of the request are shaped before it is handed back.
  fixture.users.find.mockResolvedValue([user, { id: 'user-1', username: 'tiger' }] as never);
}

describe('RoomRequestsService', () => {
  describe('create', () => {
    it('files a pending request and tells the invitee', async () => {
      const fixture = service();
      const { instance, requests, gateway, notifications } = fixture;
      resolvesInvitee(fixture, { id: 'user-2', username: 'ada' });
      fixture.blocks.findOne.mockResolvedValue(null as never);
      requests.findOne.mockResolvedValue(null as never);
      requests.save.mockImplementation(async (row: any) => ({ id: 'req-1', ...row }) as never);

      const created = await instance.create('user-1', {
        username: 'ada',
        name: ' Late Night Gaming ',
      });

      expect(requests.create).toHaveBeenCalledWith(
        expect.objectContaining({
          requesterId: 'user-1',
          inviteeId: 'user-2',
          name: 'Late Night Gaming',
          status: RoomRequestStatus.PENDING,
        }),
      );
      expect(created).toEqual(
        expect.objectContaining({ id: 'req-1', name: 'Late Night Gaming' }),
      );
      // Nothing exists yet beyond this row: the room waits on acceptance.
      expect(gateway.emitToUser).toHaveBeenCalledWith(
        'user-2',
        'room_request',
        expect.objectContaining({
          event: 'created',
          request: expect.objectContaining({ id: 'req-1' }),
        }),
      );
      expect(gateway.emitToUser).toHaveBeenCalledTimes(1);
      expect(notifications.create).toHaveBeenCalledWith(
        'user-2',
        NotificationType.ROOM_INVITE,
        expect.objectContaining({
          requestId: 'req-1',
          roomName: 'Late Night Gaming',
          actorUsername: 'tiger',
          isRoomRequest: true,
        }),
      );
    });

    it('reports a member that does not exist', async () => {
      const fixture = service();
      fixture.users.createQueryBuilder.mockReturnValue({
        where: jest.fn().mockReturnThis(),
        getOne: jest.fn().mockResolvedValue(null),
      } as never);

      await expect(
        fixture.instance.create('user-1', { username: 'ghost', name: 'Nope room' }),
      ).rejects.toBeInstanceOf(NotFoundException);
    });

    it('refuses to file one against yourself', async () => {
      const fixture = service();
      fixture.users.createQueryBuilder.mockReturnValue({
        where: jest.fn().mockReturnThis(),
        getOne: jest.fn().mockResolvedValue({ id: 'user-1', username: 'tiger' }),
      } as never);

      await expect(
        fixture.instance.create('user-1', { username: 'tiger', name: 'Solo room' }),
      ).rejects.toBeInstanceOf(BadRequestException);
    });

    it('refuses when either side has blocked the other', async () => {
      const fixture = service();
      const { instance, blocks } = fixture;
      resolvesInvitee(fixture, { id: 'user-2', username: 'ada' });
      blocks.findOne.mockResolvedValue({ blockerId: 'user-2' } as never);

      await expect(
        instance.create('user-1', { username: 'ada', name: 'Nope room' }),
      ).rejects.toBeInstanceOf(ForbiddenException);
    });

    it('refuses a second request while one is still pending', async () => {
      const fixture = service();
      const { instance, requests } = fixture;
      resolvesInvitee(fixture, { id: 'user-2', username: 'ada' });
      fixture.blocks.findOne.mockResolvedValue(null as never);
      requests.findOne.mockResolvedValue(pendingRequest() as never);

      await expect(
        instance.create('user-1', { username: 'ada', name: 'Late Night Gaming' }),
      ).rejects.toBeInstanceOf(BadRequestException);
      expect(requests.save).not.toHaveBeenCalled();
    });

    it('refuses a lo_key that is not the caller\'s to spend', async () => {
      const fixture = service();
      const { instance, loKeys } = fixture;
      resolvesInvitee(fixture, { id: 'user-2', username: 'ada' });
      fixture.blocks.findOne.mockResolvedValue(null as never);
      fixture.requests.findOne.mockResolvedValue(null as never);
      loKeys.findOne.mockResolvedValue(null as never);

      await expect(
        instance.create('user-1', { username: 'ada', name: 'Paid room', loKeyId: 'lo-1' }),
      ).rejects.toBeInstanceOf(BadRequestException);
    });
  });

  describe('list', () => {
    it('splits pending work into incoming and outgoing', async () => {
      const fixture = service();
      const { instance, requests, users } = fixture;
      requests.find.mockResolvedValue([
        pendingRequest({ id: 'req-in', requesterId: 'user-2', inviteeId: 'user-1' }),
        pendingRequest({ id: 'req-out', requesterId: 'user-1', inviteeId: 'user-3' }),
      ] as never);
      users.find.mockResolvedValue([
        { id: 'user-1', username: 'tiger', profile: null },
        { id: 'user-2', username: 'ada', profile: null },
        { id: 'user-3', username: 'sam', profile: null },
      ] as never);

      const result = await instance.list('user-1');

      expect(result.incoming.map((r: any) => r.id)).toEqual(['req-in']);
      expect(result.outgoing.map((r: any) => r.id)).toEqual(['req-out']);
      expect(result.incoming[0]).toEqual(
        expect.objectContaining({
          requester: expect.objectContaining({ username: 'ada' }),
          invitee: expect.objectContaining({ username: 'tiger' }),
        }),
      );
    });

    it('is empty rather than an error when nothing is pending', async () => {
      const { instance, requests } = service();
      requests.find.mockResolvedValue([] as never);

      await expect(instance.list('user-1')).resolves.toEqual({
        incoming: [],
        outgoing: [],
      });
    });
  });

  describe('accept', () => {
    it('creates the room the moment the invitee accepts', async () => {
      const fixture = service();
      const { instance, requests, rooms, users, gateway, notifications } = fixture;
      requests.findOne.mockResolvedValue(pendingRequest() as never);
      users.findOne.mockResolvedValue({ id: 'user-2', username: 'ada' } as never);
      rooms.createApprovedRoom.mockResolvedValue({
        roomId: 'room-9',
        name: 'Late Night Gaming',
        status: RoomStatus.ACTIVE,
      } as never);

      const room = await instance.accept('user-2', 'req-1');

      expect(rooms.createApprovedRoom).toHaveBeenCalledWith(
        'user-1',
        'user-2',
        expect.objectContaining({ name: 'Late Night Gaming', isPrivate: true }),
        undefined,
      );
      expect(requests.save).toHaveBeenCalledWith(
        expect.objectContaining({
          status: RoomRequestStatus.ACCEPTED,
          resolvedAt: expect.any(Date),
        }),
      );
      expect(room).toEqual(expect.objectContaining({ roomId: 'room-9' }));
      expect(notifications.create).toHaveBeenCalledWith(
        'user-1',
        NotificationType.ROOM_INVITE,
        expect.objectContaining({
          requestId: 'req-1',
          roomId: 'room-9',
          actorUsername: 'ada',
          roomRequestAccepted: true,
        }),
      );
      expect(gateway.emitToUser).toHaveBeenCalledWith(
        'user-1',
        'room_request',
        expect.objectContaining({
          event: 'accepted',
          requestId: 'req-1',
          room: expect.objectContaining({ roomId: 'room-9' }),
        }),
      );
    });

    it('refuses the requester from approving their own request', async () => {
      const { instance, requests } = service();
      requests.findOne.mockResolvedValue(pendingRequest() as never);

      await expect(instance.accept('user-1', 'req-1')).rejects.toBeInstanceOf(
        ForbiddenException,
      );
    });

    it('refuses an accept once the request is resolved', async () => {
      const { instance, requests } = service();
      requests.findOne.mockResolvedValue(
        pendingRequest({ status: RoomRequestStatus.DECLINED }) as never,
      );

      await expect(instance.accept('user-2', 'req-1')).rejects.toBeInstanceOf(
        BadRequestException,
      );
    });

    it('reports a request that does not exist', async () => {
      const { instance, requests } = service();
      requests.findOne.mockResolvedValue(null as never);

      await expect(instance.accept('user-2', 'nope')).rejects.toBeInstanceOf(
        NotFoundException,
      );
    });
  });

  describe('decline', () => {
    it('dismisses the request and tells the requester why', async () => {
      const fixture = service();
      const { instance, requests, users, gateway } = fixture;
      requests.findOne.mockResolvedValue(pendingRequest() as never);
      users.findOne.mockResolvedValue({ id: 'user-1', username: 'tiger' } as never);

      const result = await instance.decline('user-2', 'req-1');

      expect(result).toEqual({ status: RoomRequestStatus.DECLINED });
      expect(requests.save).toHaveBeenCalledWith(
        expect.objectContaining({
          status: RoomRequestStatus.DECLINED,
          resolvedAt: expect.any(Date),
        }),
      );
      expect(gateway.emitToUser).toHaveBeenCalledWith(
        'user-1',
        'room_request',
        expect.objectContaining({
          event: 'declined',
          requestId: 'req-1',
          username: 'tiger',
        }),
      );
    });

    it('refuses the requester from declining their own request', async () => {
      const { instance, requests } = service();
      requests.findOne.mockResolvedValue(pendingRequest() as never);

      await expect(instance.decline('user-1', 'req-1')).rejects.toBeInstanceOf(
        ForbiddenException,
      );
    });
  });
});
