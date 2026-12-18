import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  Optional,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  Block,
  LoKey,
  LoKeyStatus,
  NotificationType,
  RoomRequest,
  RoomRequestStatus,
  User,
} from '@shuk/shared';
import { In, Repository } from 'typeorm';
import { NotificationsService } from '../notifications/notifications.service';
import { RoomsGateway } from './rooms.gateway';
import { RoomsService } from './rooms.service';

type Shape = Record<string, unknown>;

/**
 * The approval half of creating a room.
 *
 * One member can no longer conjure a room around another: they file a
 * proposal here, and only the invitee's acceptance runs the real creation.
 * Both pending proposals live purely as rows, so declining has to destroy
 * nothing — the pair simply ends up where it started.
 */
@Injectable()
export class RoomRequestsService {
  constructor(
    @InjectRepository(RoomRequest)
    private requests: Repository<RoomRequest>,
    @InjectRepository(User) private users: Repository<User>,
    @InjectRepository(Block) private blocks: Repository<Block>,
    @InjectRepository(LoKey) private loKeys: Repository<LoKey>,
    private rooms: RoomsService,
    private gateway: RoomsGateway,
    @Optional() private notifications?: NotificationsService,
  ) {}

  async create(
    requesterId: string,
    dto: {
      username: string;
      name: string;
      description?: string;
      isPrivate?: boolean;
      loKeyId?: string;
    },
  ) {
    const invitee = await this.users
      .createQueryBuilder('u')
      .where('LOWER(u.username) = LOWER(:name)', { name: dto.username })
      .getOne();
    if (!invitee) throw new NotFoundException('User not found');
    if (invitee.id === requesterId) {
      throw new BadRequestException('Cannot create a room with yourself');
    }
    await this.assertNotBlocked(requesterId, invitee.id);

    const pending = await this.requests.findOne({
      where: [
        { requesterId, inviteeId: invitee.id, status: RoomRequestStatus.PENDING },
        { requesterId: invitee.id, inviteeId: requesterId, status: RoomRequestStatus.PENDING },
      ],
    });
    if (pending) {
      throw new BadRequestException('A room request between you two is already pending');
    }

    if (dto.loKeyId) {
      // Checked here so a dead key fails on submit rather than on acceptance,
      // and checked again inside creation — the gap between the two is real.
      const key = await this.loKeys.findOne({
        where: { id: dto.loKeyId, ownerId: requesterId, status: LoKeyStatus.AVAILABLE },
      });
      if (!key) throw new BadRequestException('No available lo_key');
    }

    const request = await this.requests.save(
      this.requests.create({
        requesterId,
        inviteeId: invitee.id,
        name: dto.name.trim(),
        description: dto.description?.trim() || null,
        isPrivate: dto.isPrivate ?? true,
        loKeyId: dto.loKeyId ?? null,
        status: RoomRequestStatus.PENDING,
      }),
    );

    const shaped = await this.shapeOne([requesterId, invitee.id], request);
    // The invitee is in no thread when this lands; the gateway's per-user
    // socket room is the only address that reaches them.
    this.gateway.emitToUser(invitee.id, 'room_request', {
      event: 'created',
      request: shaped,
    });
    const requester = shaped['requester'] as { username?: string | null } | undefined;
    if (this.notifications) {
      await this.notifications.create(invitee.id, NotificationType.ROOM_INVITE, {
        requestId: request.id,
        roomName: request.name,
        actorUsername: requester?.username ?? null,
        isRoomRequest: true,
      });
    }
    return shaped;
  }

  async list(userId: string) {
    const rows = await this.requests.find({
      where: [
        { inviteeId: userId, status: RoomRequestStatus.PENDING },
        { requesterId: userId, status: RoomRequestStatus.PENDING },
      ],
      order: { createdAt: 'DESC' },
    });
    if (rows.length === 0) return { incoming: [], outgoing: [] };

    const people = new Set<string>();
    for (const row of rows) {
      people.add(row.requesterId);
      people.add(row.inviteeId);
    }
    const shaped = await this.shapeAll([...people], rows);

    const incoming: Shape[] = [];
    const outgoing: Shape[] = [];
    for (const row of shaped) {
      const mine =
        (row['invitee'] as { id?: string } | null)?.id === userId;
      (mine ? incoming : outgoing).push(row);
    }
    return { incoming, outgoing };
  }

  async accept(userId: string, requestId: string) {
    const request = await this.getRequest(requestId);
    if (request.inviteeId !== userId) {
      throw new ForbiddenException('Only the invited member can respond');
    }
    if (request.status !== RoomRequestStatus.PENDING) {
      throw new BadRequestException('This request is no longer pending');
    }

    const room = await this.rooms.createApprovedRoom(
      request.requesterId,
      request.inviteeId,
      {
        name: request.name,
        description: request.description ?? undefined,
        isPrivate: request.isPrivate,
      },
      request.loKeyId ?? undefined,
    );

    request.status = RoomRequestStatus.ACCEPTED;
    request.resolvedAt = new Date();
    await this.requests.save(request);

    if (this.notifications) {
      await this.notifications.markReadByPayload?.(
        userId,
        NotificationType.ROOM_INVITE,
        'requestId',
        requestId,
      );
      const invitee = await this.users.findOne({ where: { id: userId } });
      await this.notifications.create(
        request.requesterId,
        NotificationType.ROOM_INVITE,
        {
          requestId: request.id,
          roomId: room.roomId,
          roomName: room.name,
          actorUsername: invitee?.username ?? null,
          roomRequestAccepted: true,
        },
      );
    }

    this.gateway.emitToUser(request.requesterId, 'room_request', {
      event: 'accepted',
      requestId: request.id,
      room,
    });
    return room;
  }

  async decline(userId: string, requestId: string) {
    const request = await this.getRequest(requestId);
    if (request.inviteeId !== userId) {
      throw new ForbiddenException('Only the invited member can respond');
    }
    if (request.status !== RoomRequestStatus.PENDING) {
      throw new BadRequestException('This request is no longer pending');
    }

    request.status = RoomRequestStatus.DECLINED;
    request.resolvedAt = new Date();
    await this.requests.save(request);

    if (this.notifications) {
      await this.notifications.markReadByPayload?.(
        userId,
        NotificationType.ROOM_INVITE,
        'requestId',
        requestId,
      );
    }

    // The requester may be anywhere; tell them the wait is over so the row
    // disappearing from their list is explained rather than mysterious.
    const requester = await this.users.findOne({ where: { id: request.requesterId } });
    this.gateway.emitToUser(request.requesterId, 'room_request', {
      event: 'declined',
      requestId: request.id,
      name: request.name,
      username: requester?.username ?? null,
    });
    return { status: request.status };
  }

  private async getRequest(requestId: string): Promise<RoomRequest> {
    const request = await this.requests.findOne({ where: { id: requestId } });
    if (!request) throw new NotFoundException('Request not found');
    return request;
  }

  /** Resolves both ends of requests into the identities the UI shows. */
  private async shapeAll(userIds: string[], rows: RoomRequest[]): Promise<Shape[]> {
    const users = await this.users.find({
      where: { id: In(userIds) },
      relations: { profile: true },
    });
    const byId = new Map(users.map((u) => [u.id, u]));

    const identity = (id: string) => {
      const user = byId.get(id);
      return {
        id,
        username: user?.username ?? null,
        avatarUrl: user?.profile?.avatarUrl ?? null,
      };
    };

    return rows.map((row) => ({
      id: row.id,
      name: row.name,
      description: row.description,
      isPrivate: row.isPrivate,
      status: row.status,
      createdAt: row.createdAt,
      requester: identity(row.requesterId),
      invitee: identity(row.inviteeId),
    }));
  }

  private async shapeOne(userIds: string[], row: RoomRequest): Promise<Shape> {
    const [shaped] = await this.shapeAll(userIds, [row]);
    return shaped;
  }

  private async assertNotBlocked(userId: string, otherId: string) {
    const block = await this.blocks.findOne({
      where: [
        { blockerId: userId, blockedId: otherId },
        { blockerId: otherId, blockedId: userId },
      ],
    });
    if (block) throw new ForbiddenException('Creating a room is not available with this user');
  }
}
