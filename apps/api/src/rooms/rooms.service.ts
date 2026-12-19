import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  LoKey,
  LoKeyStatus,
  Message,
  NotificationType,
  Room,
  RoomInvitation,
  RoomParticipant,
  RoomRole,
  RoomStatus,
  User,
} from '@shuk/shared';
import { randomBytes } from 'crypto';
import {
  DataSource,
  FindOptionsWhere,
  In,
  IsNull,
  LessThan,
  MoreThan,
  Not,
  Repository,
} from 'typeorm';
import { sha256 } from '../auth/crypto.util';
import { decryptText, encryptText } from '../common/crypto/message-crypto.util';
import { NotificationsService } from '../notifications/notifications.service';

const INACTIVITY_MS = 24 * 60 * 60 * 1000;

@Injectable()
export class RoomsService implements OnModuleInit {
  private readonly log = new Logger(RoomsService.name);
  private sweeper?: NodeJS.Timeout;

  constructor(
    @InjectRepository(Room) private rooms: Repository<Room>,
    @InjectRepository(RoomParticipant)
    private participants: Repository<RoomParticipant>,
    @InjectRepository(RoomInvitation)
    private invitations: Repository<RoomInvitation>,
    @InjectRepository(Message) private messages: Repository<Message>,
    @InjectRepository(LoKey) private loKeys: Repository<LoKey>,
    @InjectRepository(User) private users: Repository<User>,
    private notifications: NotificationsService,
    private dataSource: DataSource,
  ) {}

  onModuleInit() {
    this.sweeper = setInterval(() => {
      void this.sweepInactiveRooms();
    }, 15 * 60 * 1000);
    this.sweeper.unref?.();
  }

  onModuleDestroy() {
    if (this.sweeper) clearInterval(this.sweeper);
  }

  /**
   * Brings a room into existence for two members who have already agreed.
   *
   * There is nothing to invite from here: the invitee is written as a
   * participant in the same transaction, so the room is born ACTIVE and both
   * sides can talk immediately. The optional `lo_key` is spent only now, once
   * the room actually exists — a proposal that was declined costs nobody.
   */
  async createApprovedRoom(
    creatorId: string,
    memberId: string,
    dto: { name: string; description?: string; isPrivate?: boolean },
    loKeyId?: string,
  ) {
    let key: LoKey | null = null;
    if (loKeyId) {
      key = await this.loKeys.findOne({
        where: { id: loKeyId, ownerId: creatorId, status: LoKeyStatus.AVAILABLE },
      });
      if (!key) throw new BadRequestException('No available lo_key');
    }

    const now = new Date();

    return this.dataSource.transaction(async (manager) => {
      if (key) {
        key.status = LoKeyStatus.CONSUMED;
        key.consumedAt = now;
        await manager.save(key);
      }

      const room = await manager.save(
        manager.create(Room, {
          creatorId,
          name: dto.name.trim(),
          description: dto.description?.trim() ?? null,
          isPrivate: dto.isPrivate ?? true,
          status: RoomStatus.ACTIVE,
          loKeyId: key?.id ?? null,
          lastActivityAt: now,
          autoDeleteAt: new Date(now.getTime() + INACTIVITY_MS),
        }),
      );

      if (key) {
        key.roomId = room.id;
        await manager.save(key);
      }

      const members = [
        { userId: creatorId, role: RoomRole.OWNER },
        { userId: memberId, role: RoomRole.MEMBER },
      ];
      for (const member of members) {
        await manager.save(
          manager.create(RoomParticipant, {
            roomId: room.id,
            userId: member.userId,
            role: member.role,
            leftAt: null,
            // Both sides consented to this room, so it opens already read
            // rather than glowing unread on first sight.
            lastReadAt: now,
          }),
        );
      }

      return {
        roomId: room.id,
        name: room.name,
        status: room.status,
        autoDeleteAt: room.autoDeleteAt,
      };
    });
  }

  async inviteUser(actorId: string, roomId: string, inviteeUsername: string) {
    const room = await this.getRoom(roomId);
    await this.assertOwner(actorId, room);

    const invitee = await this.users
      .createQueryBuilder('u')
      .where('LOWER(u.username) = LOWER(:name)', { name: inviteeUsername })
      .getOne();
    if (!invitee) throw new NotFoundException('User not found');

    const existing = await this.participants.findOne({
      where: { roomId: room.id, userId: invitee.id },
    });
    if (existing && !existing.leftAt) {
      throw new BadRequestException('User is already a participant');
    }

    const invitationLink = await this.createInvite(room.id);
    await this.touch(room.id);
    await this.notifications.create(invitee.id, NotificationType.ROOM_INVITE, {
      roomId: room.id,
      roomName: room.name,
      fromUserId: actorId,
      // The invitee only ever learns about an invite through this payload, so
      // it has to carry the credential as well as the room it opens.
      invitationLink,
    });
    return { roomId: room.id, invitationLink };
  }

  async joinRoom(userId: string, token: string) {
    const invite = await this.invitations.findOne({
      where: { tokenHash: sha256(token) },
    });
    if (!invite || invite.consumedAt || invite.expiresAt < new Date()) {
      throw new BadRequestException('Invalid or expired invitation');
    }
    const room = await this.getRoom(invite.roomId);

    const existing = await this.participants.findOne({
      where: { roomId: room.id, userId },
    });
    if (existing && !existing.leftAt) {
      throw new BadRequestException('Already a participant');
    }

    if (existing) {
      existing.leftAt = null;
      // Rejoining does not retroactively make the messages they missed while
      // away unread — the room opens where they left it.
      existing.lastReadAt = new Date();
      await this.participants.save(existing);
    } else {
      await this.participants.save(
        this.participants.create({
          roomId: room.id,
          userId,
          role: RoomRole.MEMBER,
          leftAt: null,
          lastReadAt: new Date(),
        }),
      );
    }

    invite.consumedAt = new Date();
    await this.invitations.save(invite);

    room.status = RoomStatus.ACTIVE;
    await this.rooms.save(room);
    await this.touch(room.id);
    void this.notifications.markReadByPayload?.(
      userId,
      NotificationType.ROOM_INVITE,
      'roomId',
      room.id,
    );

    return { roomId: room.id, name: room.name, status: room.status };
  }

  async sendMessage(
    userId: string,
    roomId: string,
    text: string,
    imageUrl?: string | null,
  ) {
    await this.assertParticipant(userId, roomId);
    const cleanImageUrl = imageUrl?.trim() || null;
    const msg = await this.messages.save(
      this.messages.create({
        roomId,
        senderId: userId,
        ciphertext: encryptText(text),
        imageUrl: cleanImageUrl,
      }),
    );
    await this.touch(roomId);
    // `body` matters: this is also the REST fallback a client uses when the
    // socket is down, and without it the sender would lose their own text.
    return {
      id: msg.id,
      roomId,
      senderId: userId,
      body: text,
      imageUrl: msg.imageUrl ?? null,
      createdAt: msg.createdAt,
    };
  }

  async listMessages(
    userId: string,
    roomId: string,
    take = 200,
    before?: string,
  ) {
    await this.assertParticipant(userId, roomId);
    // Chat reads want the newest window, then chronological order for display.
    // Fetching ASC from row zero would hand back the first `take` messages and
    // hide everything a room said after that.
    const where: FindOptionsWhere<Message> = { roomId };
    const cursor = before ? new Date(before) : null;
    if (cursor && !Number.isNaN(cursor.getTime())) {
      // `before` is the createdAt of the oldest row the client already has,
      // so the next page starts strictly below it.
      where.createdAt = LessThan(cursor);
    }
    const rows = await this.messages.find({
      where,
      order: { createdAt: 'DESC' },
      take,
    });
    rows.reverse();
    return rows.map((m) => ({
      id: m.id,
      roomId: m.roomId,
      senderId: m.senderId,
      body: decryptText(m.ciphertext),
      imageUrl: m.imageUrl ?? null,
      createdAt: m.createdAt,
    }));
  }

  /** Moves the member's read pointer to now. */
  async markRoomRead(userId: string, roomId: string) {
    const participant = await this.participants.findOne({
      where: { roomId, userId },
    });
    if (!participant || participant.leftAt) {
      throw new ForbiddenException('Not a room participant');
    }
    participant.lastReadAt = new Date();
    await this.participants.save(participant);
    void this.notifications.markReadByPayload?.(
      userId,
      NotificationType.ROOM_INVITE,
      'roomId',
      roomId,
    );
    return { read: true };
  }

  async listRooms(userId: string) {
    const rows = await this.participants.find({
      where: { userId, leftAt: IsNull() },
    });
    if (rows.length === 0) return [];

    const rooms = await this.rooms.find({
      where: { id: In(rows.map((p) => p.roomId)) },
    });
    const byId = new Map(rooms.map((r) => [r.id, r]));

    // One count per room. Rooms are per-user and few, and the alternative —
    // a correlated subquery over a JOIN — buys nothing at this scale.
    const unread = new Map<string, number>();
    for (const p of rows) {
      if (!byId.has(p.roomId)) continue;
      unread.set(
        p.roomId,
        await this.messages.count({
          where: {
            roomId: p.roomId,
            senderId: Not(userId),
            createdAt: MoreThan(p.lastReadAt ?? new Date(0)),
          },
        }),
      );
    }

    return rows
      .flatMap((p) => {
        const room = byId.get(p.roomId);
        if (!room) return [];
        return [
          {
            roomId: room.id,
            name: room.name,
            description: room.description,
            isPrivate: room.isPrivate,
            status: room.status,
            lastActivityAt: room.lastActivityAt,
            autoDeleteAt: room.autoDeleteAt,
            // Invites and deletion check `creatorId`, not the participant
            // role — an owner promoted after the creator left still cannot do
            // either — so the client needs the real answer.
            isCreator: room.creatorId === userId,
            role: p.role,
            unreadCount: unread.get(room.id) ?? 0,
          },
        ];
      })
      .sort((a, b) => b.lastActivityAt.getTime() - a.lastActivityAt.getTime());
  }

  async activeParticipantIds(roomId: string): Promise<string[]> {
    const rows = await this.participants.find({
      where: { roomId, leftAt: IsNull() },
    });
    return rows.map((p) => p.userId);
  }

  async listMembers(userId: string, roomId: string) {
    await this.assertParticipant(userId, roomId);
    const rows = await this.participants.find({
      where: { roomId },
      order: { createdAt: 'ASC' },
    });
    if (rows.length === 0) return [];

    // Messages carry only `senderId`, so a room thread has nowhere to get a
    // display name from unless the roster resolves it.
    const members = await this.users.find({
      where: { id: In(rows.map((p) => p.userId)) },
      relations: { profile: true },
    });
    const byId = new Map(members.map((u) => [u.id, u]));

    return rows.map((p) => {
      const member = byId.get(p.userId);
      return {
        userId: p.userId,
        username: member?.username ?? null,
        avatarUrl: member?.profile?.avatarUrl ?? null,
        role: p.role,
        leftAt: p.leftAt,
      };
    });
  }

  async leaveRoom(userId: string, roomId: string) {
    const participant = await this.participants.findOne({
      where: { roomId, userId },
    });
    if (!participant || participant.leftAt) {
      throw new ForbiddenException('Not a room participant');
    }
    participant.leftAt = new Date();
    await this.participants.save(participant);

    const room = await this.getRoom(roomId);
    const remaining = await this.participants.count({
      where: { roomId, leftAt: IsNull() },
    });

    if (remaining === 0) {
      await this.destroyRoom(roomId);
      return { destroyed: true };
    }

    if (participant.role === RoomRole.OWNER) {
      const next = await this.participants.findOne({
        where: { roomId, leftAt: IsNull() },
        order: { createdAt: 'ASC' },
      });
      if (next) {
        next.role = RoomRole.OWNER;
        await this.participants.save(next);
      }
    }

    await this.touch(roomId);
    return { destroyed: false };
  }

  async deleteRoom(userId: string, roomId: string) {
    const room = await this.getRoom(roomId);
    if (room.creatorId !== userId) {
      throw new ForbiddenException('Only the room creator can delete the room');
    }
    await this.destroyRoom(roomId);
    return { destroyed: true };
  }

  async sweepInactiveRooms() {
    try {
      const stale = await this.rooms.find({
        where: { autoDeleteAt: LessThan(new Date()), status: Not(RoomStatus.DESTROYED) },
      });
      for (const room of stale) {
        await this.destroyRoom(room.id);
      }
      if (stale.length) {
        this.log.log(`Auto-deleted ${stale.length} inactive room(s)`);
      }
      return { deleted: stale.length };
    } catch (err) {
      this.error(err);
      return { deleted: 0 };
    }
  }

  private async createInvite(roomId: string): Promise<string> {
    const rawToken = randomBytes(32).toString('base64url');
    await this.invitations.save(
      this.invitations.create({
        roomId,
        tokenHash: sha256(rawToken),
        expiresAt: new Date(Date.now() + 7 * 24 * 3600 * 1000),
        consumedAt: null,
      }),
    );
    // The link is handed to a member, not to a browser: `join` is a POST that
    // carries the caller's JWT, so a client opens this path and replays it as
    // `POST /api/v1/rooms/join?token=`. The path must match the mounted
    // controller exactly — an earlier version omitted `/api/v1` and 404'd.
    const base = process.env.API_URL ?? 'http://localhost:3021';
    return `${base}/api/v1/rooms/join?token=${encodeURIComponent(rawToken)}`;
  }

  private async touch(roomId: string) {
    const now = new Date();
    await this.rooms.update(
      { id: roomId },
      { lastActivityAt: now, autoDeleteAt: new Date(now.getTime() + INACTIVITY_MS) },
    );
  }

  private async getRoom(roomId: string): Promise<Room> {
    const room = await this.rooms.findOne({ where: { id: roomId } });
    if (!room || room.status === RoomStatus.DESTROYED) {
      throw new NotFoundException('Room not found');
    }
    if (room.autoDeleteAt < new Date()) {
      await this.destroyRoom(roomId);
      throw new NotFoundException('Room expired');
    }
    return room;
  }

  private async destroyRoom(roomId: string) {
    await this.dataSource.transaction(async (manager) => {
      await manager.delete(Message, { roomId });
      await manager.delete(RoomInvitation, { roomId });
      await manager.delete(RoomParticipant, { roomId });
      await manager.delete(Room, { id: roomId });
    });
  }

  private async assertParticipant(userId: string, roomId: string) {
    const room = await this.getRoom(roomId);
    const p = await this.participants.findOne({ where: { roomId, userId } });
    if (!p || p.leftAt) throw new ForbiddenException('Not a room participant');
    return room;
  }

  private async assertOwner(userId: string, room: Room) {
    if (room.creatorId !== userId) {
      throw new ForbiddenException('Only the room creator can do this');
    }
  }

  private error(err: unknown) {
    this.log.error(err instanceof Error ? err.message : String(err));
  }
}