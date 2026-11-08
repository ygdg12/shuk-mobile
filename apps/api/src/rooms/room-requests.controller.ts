import { Body, Controller, Get, Param, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsBoolean, IsOptional, IsString, MaxLength, MinLength } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { RoomRequestsService } from './room-requests.service';

class CreateRoomRequestDto {
  /** The member whose approval decides whether the room ever exists. */
  @IsString()
  @MinLength(2)
  username!: string;

  @IsString()
  @MinLength(3)
  @MaxLength(200)
  name!: string;

  @IsOptional()
  @IsString()
  @MaxLength(2000)
  description?: string;

  @IsOptional()
  @IsBoolean()
  isPrivate?: boolean;

  @IsOptional()
  @IsString()
  loKeyId?: string;
}

@ApiTags('room-requests')
@Controller('room-requests')
export class RoomRequestsController {
  constructor(private requests: RoomRequestsService) {}

  @Get()
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  list(@CurrentUser() user: { sub: string }) {
    return this.requests.list(user.sub);
  }

  @Post()
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  create(@CurrentUser() user: { sub: string }, @Body() dto: CreateRoomRequestDto) {
    return this.requests.create(user.sub, dto);
  }

  @Post(':id/accept')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  accept(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.requests.accept(user.sub, id);
  }

  @Post(':id/decline')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  decline(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.requests.decline(user.sub, id);
  }
}
