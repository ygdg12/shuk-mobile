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
import { Notification } from '@shuk/shared';
import { Server, Socket } from 'socket.io';

@WebSocketGateway({ namespace: '/notifications', cors: { origin: '*' } })
@Injectable()
export class NotificationsGateway implements OnGatewayConnection, OnGatewayDisconnect {
  @WebSocketServer()
  server!: Server;

  private userSockets = new Map<string, Set<string>>();

  constructor(private jwt: JwtService) {}

  handleConnection(client: Socket) {
    const token =
      (client.handshake.auth?.token as string) ||
      (client.handshake.headers.authorization?.replace('Bearer ', '') ?? '');
    try {
      const payload = this.jwt.verify(token, {
        secret: process.env.JWT_ACCESS_SECRET,
      }) as { sub: string };
      const set = this.userSockets.get(payload.sub) ?? new Set();
      set.add(client.id);
      this.userSockets.set(payload.sub, set);
      client.data.userId = payload.sub;
    } catch {
      client.disconnect();
    }
  }

  handleDisconnect(client: Socket) {
    const userId = client.data.userId as string | undefined;
    if (!userId) return;
    const set = this.userSockets.get(userId);
    if (!set) return;
    set.delete(client.id);
    if (set.size === 0) this.userSockets.delete(userId);
  }

  emitToUser(userId: string, notification: Notification) {
    const sockets = this.userSockets.get(userId);
    if (!sockets) return;
    for (const id of sockets) {
      this.server.to(id).emit('notification', notification);
    }
  }

  emitUnreadCount(userId: string, count: number) {
    const sockets = this.userSockets.get(userId);
    if (!sockets) return;
    for (const id of sockets) {
      this.server.to(id).emit('unread_count', { count });
    }
  }

  @SubscribeMessage('ping')
  ping(@ConnectedSocket() client: Socket, @MessageBody() _data: unknown) {
    client.emit('pong', { ok: true });
  }
}
