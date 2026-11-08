import { Body, Controller, Get, Put, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { UpdatePreferencesDto } from './dto/preferences.dto';
import { PreferencesService } from './preferences.service';

@ApiTags('preferences')
@Controller('preferences')
export class PreferencesController {
  constructor(private preferences: PreferencesService) {}

  /** Public: the signup picker needs the catalog before an account exists. */
  @Get('topics')
  catalog() {
    return this.preferences.catalog();
  }

  @Get('me')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  me(@CurrentUser() user: { sub: string }) {
    return this.preferences.getForUser(user.sub);
  }

  @Put('me')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  updateMe(
    @CurrentUser() user: { sub: string },
    @Body() dto: UpdatePreferencesDto,
  ) {
    return this.preferences.updateForUser(
      user.sub,
      dto.topics,
      dto.completeOnboarding ?? true,
    );
  }
}
