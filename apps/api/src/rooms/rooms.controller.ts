import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsInt,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { RoomsService } from './rooms.service';

class InviteUserDto {
  @IsString()
  @MinLength(2)
  username!: string;
}

class SendMessageDto {
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  text?: string;

  @IsOptional()
  @IsString()
  @MaxLength(2048)
  imageUrl?: string;
}

/** Query DTO: values arrive as strings from the URL, so `take` needs @Type. */
export class ListMessagesDto {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(500)
  take?: number;

  /** `createdAt` of the oldest row the caller already has; the next page. */
  @IsOptional()
  @IsString()
  before?: string;
}

@ApiTags('rooms')
@Controller('rooms')
export class RoomsController {
  constructor(private rooms: RoomsService) {}

  @Get()
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  list(@CurrentUser() user: { sub: string }) {
    return this.rooms.listRooms(user.sub);
  }

  @Post('join')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  join(@CurrentUser() user: { sub: string }, @Query('token') token: string) {
    return this.rooms.joinRoom(user.sub, token);
  }

  @Post(':id/invite')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  invite(
    @CurrentUser() user: { sub: string },
    @Param('id') id: string,
    @Body() dto: InviteUserDto,
  ) {
    return this.rooms.inviteUser(user.sub, id, dto.username);
  }

  @Get(':id/members')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  members(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.rooms.listMembers(user.sub, id);
  }

  @Get(':id/messages')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  messages(
    @CurrentUser() user: { sub: string },
    @Param('id') id: string,
    @Query() query: ListMessagesDto,
  ) {
    return this.rooms.listMessages(user.sub, id, query.take ?? 200, query.before);
  }

  @Post(':id/messages')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  send(
    @CurrentUser() user: { sub: string },
    @Param('id') id: string,
    @Body() dto: SendMessageDto,
  ) {
    const text = dto.text?.trim() ?? '';
    const imageUrl = dto.imageUrl?.trim();
    if (!text && !imageUrl) {
      throw new BadRequestException('A message needs text or an image');
    }
    return this.rooms.sendMessage(user.sub, id, text, imageUrl);
  }

  @Post(':id/read')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  read(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.rooms.markRoomRead(user.sub, id);
  }

  @Post(':id/leave')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  leave(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.rooms.leaveRoom(user.sub, id);
  }

  @Delete(':id')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  remove(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.rooms.deleteRoom(user.sub, id);
  }
}