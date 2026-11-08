import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { PostMedia } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { MediaController } from './media.controller';
import { MediaService } from './media.service';
import { MinioStorage } from './minio.storage';
import { ObjectStorage } from './storage.interface';

@Module({
  imports: [TypeOrmModule.forFeature([PostMedia]), AuthModule],
  controllers: [MediaController],
  providers: [
    MinioStorage,
    { provide: ObjectStorage, useExisting: MinioStorage },
    MediaService,
  ],
  exports: [MediaService],
})
export class MediaModule {}
