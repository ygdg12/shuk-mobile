import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsEmail,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Matches,
  MaxLength,
  MinLength,
} from 'class-validator';

/**
 * Registration only collects credentials. The username is chosen on a later
 * step (after the email is verified) so that awaiting the code does not hold a
 * public identity hostage; see the `username` route.
 */
export class SignupDto {
  @ApiProperty()
  @IsEmail()
  email!: string;

  @ApiProperty({ minLength: 8 })
  @IsString()
  @MinLength(8)
  password!: string;
}

export class VerifyEmailDto {
  @ApiProperty()
  @IsEmail()
  email!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(6, 6)
  otp?: string;

  /** Accepted alias for `otp` — the public docs have always called it `code`. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(6, 6)
  code?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  token?: string;
}

export class ResendVerificationDto {
  @ApiProperty()
  @IsEmail()
  email!: string;
}

export class SetUsernameDto {
  @ApiProperty()
  @IsString()
  @Matches(/^[a-zA-Z0-9_]{3,20}$/)
  username!: string;
}

/**
 * Enrollment is idempotent per install: the client generates the device id
 * once (kept in secure storage), so re-enrolling replaces the stored
 * credential instead of stacking duplicate devices.
 */
export class EnrollDeviceDto {
  @ApiProperty()
  @IsUUID()
  id!: string;

  @ApiProperty({ maxLength: 120 })
  @IsString()
  @MaxLength(120)
  deviceName!: string;
}

export class DeviceLoginDto {
  @ApiProperty()
  @IsUUID()
  id!: string;

  @ApiProperty()
  @IsString()
  deviceSecret!: string;
}

/**
 * Sign-in accepts either the account's public `username` or the `email` it was
 * registered with, so someone who has forgotten their username is not locked
 * out. Exactly one identifier is used: `username` wins if both are sent.
 */
export class LoginDto {
  @ApiPropertyOptional({ minLength: 3, maxLength: 20 })
  @IsOptional()
  @IsString()
  @Matches(/^[a-zA-Z0-9_]{3,20}$/)
  username?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsEmail()
  email?: string;

  @ApiProperty()
  @IsString()
  password!: string;
}

export class RefreshDto {
  @ApiProperty()
  @IsString()
  refreshToken!: string;
}

export class LogoutDto {
  @ApiProperty()
  @IsString()
  refreshToken!: string;
}

export class ForgotPasswordDto {
  @ApiProperty()
  @IsEmail()
  email!: string;
}

export class ResetPasswordDto {
  @ApiProperty()
  @IsString()
  token!: string;

  @ApiProperty({ minLength: 8 })
  @IsString()
  @MinLength(8)
  newPassword!: string;
}
