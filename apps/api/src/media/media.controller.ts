import {
  BadRequestException,
  Body,
  Controller,
  Post,
  Put,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsIn, IsInt, IsOptional, IsString, Max, Min } from 'class-validator';
import { Request } from 'express';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { MediaService } from './media.service';
import { normalizeMime } from './mime.util';

class RequestUploadDto {
  @IsString()
  mimeType!: string;

  @IsInt()
  @Min(1)
  @Max(100 * 1024 * 1024)
  sizeBytes!: number;

  @IsOptional()
  @IsString()
  @IsIn(['post', 'chat'])
  scope?: 'post' | 'chat';
}

@ApiTags('media')
@Controller('media')
export class MediaController {
  constructor(private media: MediaService) {}

  @Post('upload-url')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  requestUpload(@Body() dto: RequestUploadDto) {
    return this.media.requestUpload(dto.mimeType, dto.sizeBytes, dto.scope);
  }

  @Put('proxy-upload')
  async proxyUpload(@Query('token') token: string, @Req() req: Request) {
    const payload = this.media.verifyProxyToken(token);
    const rawContentType = req.headers['content-type'] ?? '';
    const contentType = rawContentType ? normalizeMime(rawContentType) : '';
    if (contentType && contentType !== normalizeMime(payload.mimeType)) {
      throw new BadRequestException('Upload content type does not match the request');
    }
    const maxBytes = Number(process.env.MEDIA_MAX_MB ?? 25) * 1024 * 1024;
    if (payload.sizeBytes > maxBytes) {
      throw new BadRequestException('File too large');
    }
    const chunks: Buffer[] = [];
    let received = 0;
    for await (const chunk of req as AsyncIterable<Buffer>) {
      received += chunk.length;
      if (received > maxBytes || received > payload.sizeBytes) {
        throw new BadRequestException('File too large');
      }
      chunks.push(Buffer.from(chunk));
    }
    await this.media.storeProxiedUpload(
      payload.key,
      payload.mimeType,
      Buffer.concat(chunks),
      payload.sizeBytes,
    );
    return { ok: true };
  }
}
