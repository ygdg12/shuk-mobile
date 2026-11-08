import { Body, Controller, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsInt, IsString, Max, Min } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { MediaService } from './media.service';

class RequestUploadDto {
  @IsString()
  mimeType!: string;

  @IsInt()
  @Min(1)
  @Max(100 * 1024 * 1024)
  sizeBytes!: number;
}

@ApiTags('media')
@Controller('media')
export class MediaController {
  constructor(private media: MediaService) {}

  @Post('upload-url')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  requestUpload(@Body() dto: RequestUploadDto) {
    return this.media.requestUpload(dto.mimeType, dto.sizeBytes);
  }
}
