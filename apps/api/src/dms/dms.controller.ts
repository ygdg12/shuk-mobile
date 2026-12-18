import {
  BadRequestException,
  Body,
  Controller,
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
import { DmsService } from './dms.service';

class StartDmDto {
  @IsString()
  @MinLength(2)
  username!: string;
}

class SendDmDto {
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
  @Max(200)
  take?: number;

  /** `createdAt` of the oldest row the caller already has; the next page. */
  @IsOptional()
  @IsString()
  before?: string;
}

@ApiTags('dms')
@Controller('dms')
@UseGuards(JwtAuthGuard)
@ApiBearerAuth()
export class DmsController {
  constructor(private dms: DmsService) {}

  @Get()
  list(@CurrentUser() user: { sub: string }) {
    return this.dms.listConversations(user.sub);
  }

  @Post()
  start(@CurrentUser() user: { sub: string }, @Body() dto: StartDmDto) {
    return this.dms.findOrCreateConversation(user.sub, dto.username);
  }

  @Get(':id/messages')
  messages(
    @CurrentUser() user: { sub: string },
    @Param('id') id: string,
    @Query() query: ListMessagesDto,
  ) {
    return this.dms.listMessages(user.sub, id, query.take ?? 50, query.before);
  }

  @Post(':id/messages')
  send(
    @CurrentUser() user: { sub: string },
    @Param('id') id: string,
    @Body() dto: SendDmDto,
  ) {
    const text = dto.text?.trim() ?? '';
    const imageUrl = dto.imageUrl?.trim();
    if (!text && !imageUrl) {
      throw new BadRequestException('A message needs text or an image');
    }
    return this.dms.sendMessage(user.sub, id, text, imageUrl);
  }

  @Post(':id/read')
  markRead(@CurrentUser() user: { sub: string }, @Param('id') id: string) {
    return this.dms.markRead(user.sub, id);
  }
}