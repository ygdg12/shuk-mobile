import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Block, Conversation, DmMessage, User } from '@shuk/shared';
import { JwtModule } from '@nestjs/jwt';
import { AuthModule } from '../auth/auth.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { DmsController } from './dms.controller';
import { DmsGateway } from './dms.gateway';
import { DmsService } from './dms.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([Conversation, DmMessage, User, Block]),
    AuthModule,
    NotificationsModule,
    JwtModule.register({}),
  ],
  controllers: [DmsController],
  providers: [DmsService, DmsGateway],
})
export class DmsModule {}