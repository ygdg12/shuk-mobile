import { Body, Controller, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { OptionalJwtAuthGuard } from '../auth/optional-jwt.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { UsersService } from './users.service';

class UpdateProfileDto {
  @IsOptional()
  @IsString()
  @MaxLength(500)
  bio?: string;

  @IsOptional()
  @IsString()
  @MaxLength(512)
  avatarUrl?: string;

  @IsOptional()
  @IsString()
  @MaxLength(512)
  bannerUrl?: string;
}

class ImageUploadUrlDto {
  @IsString()
  mimeType!: string;

  @IsInt()
  @Min(1)
  @Max(10 * 1024 * 1024)
  sizeBytes!: number;
}

class FinalizeImageDto {
  @IsString()
  key!: string;

  @IsString()
  mimeType!: string;
}

@ApiTags('users')
@Controller('users')
export class UsersController {
  constructor(private users: UsersService) {}

  @Get('me')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  async me(@CurrentUser() user: { sub: string; username?: string }) {
    if (!user.username) return { id: user.sub };
    return this.users.getByUsername(user.username);
  }

  @Patch('me')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  updateMe(@CurrentUser() user: { sub: string }, @Body() dto: UpdateProfileDto) {
    return this.users.updateProfile(user.sub, dto.bio, dto.avatarUrl, dto.bannerUrl);
  }

  @Post('me/avatar/upload-url')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  avatarUploadUrl(
    @CurrentUser() user: { sub: string },
    @Body() dto: ImageUploadUrlDto,
  ) {
    return this.users.requestAvatarUpload(dto.mimeType, dto.sizeBytes);
  }

  @Post('me/avatar')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  setAvatar(@CurrentUser() user: { sub: string }, @Body() dto: FinalizeImageDto) {
    return this.users.setAvatar(user.sub, dto.key, dto.mimeType);
  }

  @Post('me/banner/upload-url')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  bannerUploadUrl(
    @CurrentUser() user: { sub: string },
    @Body() dto: ImageUploadUrlDto,
  ) {
    return this.users.requestBannerUpload(dto.mimeType, dto.sizeBytes);
  }

  @Post('me/banner')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  setBanner(@CurrentUser() user: { sub: string }, @Body() dto: FinalizeImageDto) {
    return this.users.setBanner(user.sub, dto.key, dto.mimeType);
  }

  @Get(':username')
  @UseGuards(OptionalJwtAuthGuard)
  profile(@Param('username') username: string) {
    return this.users.getByUsername(username);
  }

  @Get(':username/posts')
  @UseGuards(OptionalJwtAuthGuard)
  async userPosts(@Param('username') username: string, @Query('cursor') cursor?: string) {
    const profile = await this.users.getByUsername(username);
    return this.users.listPosts(profile.id, cursor);
  }
}
