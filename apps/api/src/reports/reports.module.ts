import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Comment, Post, Report } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { CommunityReportsController, ReportsController } from './reports.controller';
import { ReportsService } from './reports.service';

@Module({
  imports: [TypeOrmModule.forFeature([Report, Post, Comment]), AuthModule],
  controllers: [ReportsController, CommunityReportsController],
  providers: [ReportsService],
  exports: [ReportsService],
})
export class ReportsModule {}
