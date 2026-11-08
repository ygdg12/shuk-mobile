import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  Param,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { AuthService } from './auth.service';
import {
  DeviceLoginDto,
  EnrollDeviceDto,
  ForgotPasswordDto,
  LoginDto,
  LogoutDto,
  RefreshDto,
  ResendVerificationDto,
  ResetPasswordDto,
  SetUsernameDto,
  SignupDto,
  VerifyEmailDto,
} from './dto/auth.dto';
import { AuthRequest, JwtAuthGuard, RegistrationTokenGuard } from './jwt-auth.guard';

@ApiTags('auth')
@Controller('auth')
export class AuthController {
  constructor(private auth: AuthService) {}

  @Post('signup')
  @Throttle({ auth: { limit: 10, ttl: 60_000 } })
  signup(@Body() dto: SignupDto) {
    return this.auth.signup(dto);
  }

  @Post('verify-email')
  @Throttle({ auth: { limit: 20, ttl: 60_000 } })
  verifyEmail(@Body() dto: VerifyEmailDto) {
    return this.auth.verifyEmail(dto);
  }

  @Post('resend-verification')
  @Throttle({ auth: { limit: 5, ttl: 60_000 } })
  resendVerification(@Body() dto: ResendVerificationDto) {
    return this.auth.resendVerification(dto);
  }

  @Post('username')
  @ApiBearerAuth()
  @UseGuards(RegistrationTokenGuard)
  setUsername(@Req() req: AuthRequest, @Body() dto: SetUsernameDto) {
    return this.auth.setUsername(req.user!.sub, dto);
  }

  @Get('suggest-username')
  @Throttle({ auth: { limit: 30, ttl: 60_000 } })
  suggestUsername() {
    return this.auth.suggestUsername();
  }

  @Post('login')
  @Throttle({ auth: { limit: 15, ttl: 60_000 } })
  login(@Body() dto: LoginDto, @Headers('user-agent') ua?: string) {
    return this.auth.login(dto, ua ? { userAgent: ua } : undefined);
  }

  @Post('refresh')
  @Throttle({ auth: { limit: 30, ttl: 60_000 } })
  refresh(@Body() dto: RefreshDto) {
    return this.auth.refresh(dto.refreshToken);
  }

  @Post('logout')
  logout(@Body() dto: LogoutDto) {
    return this.auth.logout(dto.refreshToken);
  }

  @Post('forgot-password')
  @Throttle({ auth: { limit: 5, ttl: 60_000 } })
  forgotPassword(@Body() dto: ForgotPasswordDto) {
    return this.auth.forgotPassword(dto);
  }

  @Post('reset-password')
  @Throttle({ auth: { limit: 10, ttl: 60_000 } })
  resetPassword(@Body() dto: ResetPasswordDto) {
    return this.auth.resetPassword(dto);
  }

  @Get('sessions')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  listSessions(@Req() req: AuthRequest) {
    return this.auth.listSessions(req.user!.sub);
  }

  @Delete('sessions/:id')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  revokeSession(@Req() req: AuthRequest, @Param('id') id: string) {
    return this.auth.revokeSession(req.user!.sub, id);
  }

  @Post('devices/enroll')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  @Throttle({ auth: { limit: 10, ttl: 60_000 } })
  enrollDevice(@Req() req: AuthRequest, @Body() dto: EnrollDeviceDto) {
    return this.auth.enrollDevice(req.user!.sub, dto);
  }

  @Post('devices/login')
  @Throttle({ auth: { limit: 10, ttl: 60_000 } })
  deviceLogin(@Body() dto: DeviceLoginDto) {
    return this.auth.deviceLogin(dto);
  }

  @Get('devices')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  listDevices(@Req() req: AuthRequest) {
    return this.auth.listDevices(req.user!.sub);
  }

  @Delete('devices/:id')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  revokeDevice(@Req() req: AuthRequest, @Param('id') id: string) {
    return this.auth.revokeDevice(req.user!.sub, id);
  }
}
