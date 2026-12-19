import { Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import {
  ConnectedSocket,
  MessageBody,
  OnGatewayConnection,
  OnGatewayDisconnect,
  SubscribeMessage,
  WebSocketGateway,
  WebSocketServer,
} from '@nestjs/websockets';
import { Server, Socket } from 'socket.io';
import { normalizeChatImageUrl } from '../common/utils/chat-image-url.util';
import { RoomsService } from './rooms.service';

/** Socket.IO room every one of a user's connections joins on handshake. */
const userRoom = (userId: string) => `user:${userId}`;

@WebSocketGateway({ namespace: '/rooms', cors: { origin: '*' } })
@Injectable()
export class RoomsGateway implements OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server!: Server;

  private socketRooms = new Map<string, Set<string>>();

  constructor(
    private jwt: JwtService,
    private roomsService: RoomsService,
  ) {}

  handleConnection(client: Socket) {
    const token =
      (client.handshake.auth?.token as string) ||
      (client.handshake.headers.authorization?.replace('Bearer ', '') ?? '');
    try {
      const payload = this.jwt.verify(token, {
        secret: process.env.JWT_ACCESS_SECRET,
      }) as { sub: string };
      client.data.userId = payload.sub;
      // Every authenticated socket sits in a room named after its user, so a
      // service can address one member without knowing which socket they are
      // on — that is how a room request reaches someone in no thread at all.
      void client.join(userRoom(payload.sub));
    } catch {
      client.disconnect();
    }
  }

  /** Delivers `event` to every socket `userId` currently has open. */
  emitToUser(userId: string, event: string, payload: unknown) {
    this.server.to(userRoom(userId)).emit(event, payload);
  }

  handleDisconnect(client: Socket) {
    this.socketRooms.delete(client.id);
  }

  @SubscribeMessage('join')
  async joinRoom(
    @ConnectedSocket() client: Socket,
    @MessageBody() body: { roomId?: string },
  ) {
    const userId = client.data.userId as string | undefined;
    if (!userId || !body?.roomId) {
      return { ok: false };
    }
    try {
      await this.roomsService.listMessages(userId, body.roomId);
    } catch {
      return { ok: false, error: 'forbidden' };
    }
    await client.join(body.roomId);
    const set = this.socketRooms.get(client.id) ?? new Set();
    set.add(body.roomId);
    this.socketRooms.set(client.id, set);
    return { ok: true, roomId: body.roomId };
  }

  /** Broadcasts a saved room message to the room and its active participants. */
  async emitMessage(saved: { roomId: string; [key: string]: unknown }) {
    if (!this.server) return;
    const memberIds = await this.roomsService
      .activeParticipantIds(saved.roomId)
      .catch(() => [] as string[]);
    const targets = [...new Set([saved.roomId, ...memberIds.map(userRoom)])];
    this.server.to(targets).emit('message', saved);
  }

  @SubscribeMessage('message')
  async sendMessage(
    @ConnectedSocket() client: Socket,
    @MessageBody() body: { roomId?: string; text?: string; imageUrl?: string },
  ) {
    const userId = client.data.userId as string | undefined;
    const text = body?.text?.trim() ?? '';
    const imageUrl = normalizeChatImageUrl(body?.imageUrl);
    if (!userId || !body?.roomId || (!text && !imageUrl)) {
      return { ok: false };
    }
    try {
      const saved = await this.roomsService.sendMessage(
        userId,
        body.roomId,
        text,
        imageUrl,
      );
      const payload = {
        id: saved.id,
        roomId: body.roomId,
        senderId: userId,
        body: text,
        imageUrl: saved.imageUrl,
        createdAt: saved.createdAt,
      };
      await this.emitMessage(payload);
      return { ok: true, ...payload };
    } catch {
      return { ok: false, error: 'forbidden' };
    }
  }

  @SubscribeMessage('typing')
  typing(
    @ConnectedSocket() client: Socket,
    @MessageBody() body: { roomId?: string; isTyping?: boolean },
  ) {
    const userId = client.data.userId as string | undefined;
    if (!userId || !body?.roomId) return { ok: false };
    // Membership is not re-checked against the database: the socket only gets
    // into a Socket.IO room through `join`, which does check.
    if (!this.socketRooms.get(client.id)?.has(body.roomId)) return { ok: false };
    // `to` excludes the sender — they do not need telling they are typing.
    client.to(body.roomId).emit('typing', {
      roomId: body.roomId,
      userId,
      isTyping: body.isTyping !== false,
    });
    return { ok: true };
  }

  @SubscribeMessage('leave')
  async leaveRoom(
    @ConnectedSocket() client: Socket,
    @MessageBody() body: { roomId?: string },
  ) {
    if (!body?.roomId) return { ok: false };
    await client.leave(body.roomId);
    this.socketRooms.get(client.id)?.delete(body.roomId);
    return { ok: true };
  }
}
