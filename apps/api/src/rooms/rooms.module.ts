import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import {
  Block,
  LoKey,
  Message,
  Room,
  RoomInvitation,
  RoomParticipant,
  RoomRequest,
  User,
} from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { JwtModule } from '@nestjs/jwt';
import { RoomRequestsController } from './room-requests.controller';
import { RoomRequestsService } from './room-requests.service';
import { RoomsController } from './rooms.controller';
import { RoomsGateway } from './rooms.gateway';
import { RoomsService } from './rooms.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      Room,
      RoomParticipant,
      RoomInvitation,
      RoomRequest,
      Message,
      LoKey,
      Block,
      User,
    ]),
    AuthModule,
    NotificationsModule,
    JwtModule.register({}),
  ],
  controllers: [RoomsController, RoomRequestsController],
  providers: [RoomsService, RoomsGateway, RoomRequestsService],
})
export class RoomsModule {}
