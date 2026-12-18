import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { NotificationsService } from './notifications.service';

class RegisterDeviceDto {
  @IsString()
  @MaxLength(512)
  token!: string;

  @IsOptional()
  @IsString()
  @IsIn(['android', 'ios', 'web'])
  platform?: string;
}

@ApiTags('notifications')
@Controller('notifications')
export class NotificationsController {
  constructor(private notifications: NotificationsService) {}

  @Get()
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  list(
    @CurrentUser() user: { sub: string },
    @Query('cursor') cursor?: string,
    @Query('unreadOnly') unreadOnly?: string,
  ) {
    return this.notifications.list(user.sub, cursor, unreadOnly === 'true');
  }

  @Get('unread-count')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  unread(@CurrentUser() user: { sub: string }) {
    return this.notifications.unreadCount(user.sub);
  }

  @Get('push-status')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  pushStatus(@CurrentUser() user: { sub: string }) {
    return this.notifications.pushStatus(user.sub);
  }

  @Get(':id')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  get(@CurrentUser() user: { sub: string }, @Param('id', ParseUUIDPipe) id: string) {
    return this.notifications.get(user.sub, id);
  }

  @Patch(':id/read')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  markRead(@CurrentUser() user: { sub: string }, @Param('id', ParseUUIDPipe) id: string) {
    return this.notifications.markRead(user.sub, id);
  }

  @Post('read-all')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  markAll(@CurrentUser() user: { sub: string }) {
    return this.notifications.markAllRead(user.sub);
  }

  @Post('devices')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  registerDevice(
    @CurrentUser() user: { sub: string },
    @Body() dto: RegisterDeviceDto,
  ) {
    return this.notifications.registerDevice(
      user.sub,
      dto.token,
      dto.platform ?? 'android',
    );
  }

  @Delete('devices/:token')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  removeDevice(
    @CurrentUser() user: { sub: string },
    @Param('token') token: string,
  ) {
    return this.notifications.removeDevice(user.sub, decodeURIComponent(token));
  }
}
