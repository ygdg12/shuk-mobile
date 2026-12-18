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
import { DmsService } from './dms.service';

const allowedImageUrl = (raw?: string): string | null => {
  const value = raw?.trim();
  if (!value || value.length > 2048) return null;
  try {
    const url = new URL(value);
    return url.protocol === 'http:' || url.protocol === 'https:' ? value : null;
  } catch {
    return null;
  }
};

@WebSocketGateway({ namespace: '/dms', cors: { origin: '*' } })
@Injectable()
export class DmsGateway implements OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server!: Server;

  private socketRooms = new Map<string, Set<string>>();

  constructor(
    private jwt: JwtService,
    private dms: DmsService,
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
    } catch {
      client.disconnect();
    }
  }

  handleDisconnect(client: Socket) {
    this.socketRooms.delete(client.id);
  }

  @SubscribeMessage('join')
  async joinConversation(
    @ConnectedSocket() client: Socket,
    @MessageBody() body: { conversationId?: string },
  ) {
    const userId = client.data.userId as string | undefined;
    if (!userId || !body?.conversationId) return { ok: false };
    try {
      await this.dms.listMessages(userId, body.conversationId, 1);
    } catch {
      return { ok: false, error: 'forbidden' };
    }
    await client.join(body.conversationId);
    const set = this.socketRooms.get(client.id) ?? new Set<string>();
    set.add(body.conversationId);
    this.socketRooms.set(client.id, set);
    return { ok: true, conversationId: body.conversationId };
  }

  @SubscribeMessage('leave')
  async leaveConversation(
    @ConnectedSocket() client: Socket,
    @MessageBody() body: { conversationId?: string },
  ) {
    if (!body?.conversationId) return { ok: false };
    await client.leave(body.conversationId);
    this.socketRooms.get(client.id)?.delete(body.conversationId);
    return { ok: true };
  }

  @SubscribeMessage('message')
  async sendMessage(
    @ConnectedSocket() client: Socket,
    @MessageBody()
    body: { conversationId?: string; text?: string; imageUrl?: string },
  ) {
    const userId = client.data.userId as string | undefined;
    const text = body?.text?.trim() ?? '';
    const imageUrl = allowedImageUrl(body?.imageUrl);
    if (!userId || !body?.conversationId || (!text && !imageUrl)) {
      return { ok: false };
    }
    try {
      const saved = await this.dms.sendMessage(
        userId,
        body.conversationId,
        text,
        imageUrl,
      );
      this.server.to(body.conversationId).emit('message', saved);
      return { ok: true, ...saved };
    } catch {
      return { ok: false, error: 'forbidden' };
    }
  }

  @SubscribeMessage('typing')
  typing(
    @ConnectedSocket() client: Socket,
    @MessageBody() body: { conversationId?: string; isTyping?: boolean },
  ) {
    const userId = client.data.userId as string | undefined;
    if (!userId || !body?.conversationId) return { ok: false };
    if (!this.socketRooms.get(client.id)?.has(body.conversationId)) {
      return { ok: false };
    }
    client.to(body.conversationId).emit('typing', {
      conversationId: body.conversationId,
      userId,
      isTyping: body.isTyping !== false,
    });
    return { ok: true };
  }

  @SubscribeMessage('read')
  async markRead(
    @ConnectedSocket() client: Socket,
    @MessageBody() body: { conversationId?: string },
  ) {
    const userId = client.data.userId as string | undefined;
    if (!userId || !body?.conversationId) return { ok: false };
    try {
      await this.dms.markRead(userId, body.conversationId);
      this.server.to(body.conversationId).emit('read', {
        conversationId: body.conversationId,
        byUserId: userId,
      });
      return { ok: true };
    } catch {
      return { ok: false, error: 'forbidden' };
    }
  }
}