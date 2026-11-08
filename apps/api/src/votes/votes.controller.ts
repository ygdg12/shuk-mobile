import { Body, Controller, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { VoteTargetType, VoteValue } from '@shuk/shared';
import { IsEnum, IsIn, IsUUID } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { VotesService } from './votes.service';

class CastVoteDto {
  @IsEnum(VoteTargetType)
  targetType!: VoteTargetType;

  @IsUUID()
  targetId!: string;

  @IsIn([1, -1])
  value!: VoteValue;
}

@ApiTags('votes')
@Controller('votes')
export class VotesController {
  constructor(private votes: VotesService) {}

  @Post()
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  cast(@CurrentUser() user: { sub: string }, @Body() dto: CastVoteDto) {
    return this.votes.cast(user.sub, dto.targetType, dto.targetId, dto.value);
  }
}
