import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { TypeOrmModule } from '@nestjs/typeorm';
import {
  AuthDevice,
  EmailVerification,
  PasswordReset,
  RefreshToken,
  User,
  UserProfile,
} from '@shuk/shared';
import { MailModule } from '../mail/mail.module';
import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';
import { JwtAuthGuard, RegistrationTokenGuard } from './jwt-auth.guard';
import { OptionalJwtAuthGuard } from './optional-jwt.guard';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      User,
      UserProfile,
      RefreshToken,
      EmailVerification,
      PasswordReset,
      AuthDevice,
    ]),
    JwtModule.register({}),
    MailModule,
  ],
  controllers: [AuthController],
  providers: [AuthService, JwtAuthGuard, RegistrationTokenGuard, OptionalJwtAuthGuard],
  exports: [JwtAuthGuard, OptionalJwtAuthGuard, JwtModule],
})
export class AuthModule {}
