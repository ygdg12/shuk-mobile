import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  Logger,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { InjectRepository } from '@nestjs/typeorm';
import { timingSafeEqual } from 'crypto';
import {
  AuthDevice,
  EmailVerification,
  PasswordReset,
  RefreshToken,
  User,
  UserProfile,
  UserStatus,
} from '@shuk/shared';
import { Repository } from 'typeorm';
import { v4 as uuidv4 } from 'uuid';
import { MailService } from '../mail/mail.service';
import {
  generateOtp,
  hashPassword,
  randomToken,
  sha256,
  verifyPassword,
} from './crypto.util';
import {
  DeviceLoginDto,
  EnrollDeviceDto,
  ForgotPasswordDto,
  LoginDto,
  ResendVerificationDto,
  ResetPasswordDto,
  SetUsernameDto,
  SignupDto,
  VerifyEmailDto,
} from './dto/auth.dto';
import { validateUsername } from './username.validator';
import { buildUsernameCandidate } from './username-suggester';

export interface TokenPair {
  accessToken: string;
  refreshToken: string;
  expiresIn: string;
}

/** A single verification code stays valid for a short window. */
const OTP_TTL_MS = 15 * 60 * 1000;

/** Wrong guesses after which a code is burned and a new one required. */
const MAX_OTP_ATTEMPTS = 5;

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);

  constructor(
    @InjectRepository(User) private users: Repository<User>,
    @InjectRepository(UserProfile) private profiles: Repository<UserProfile>,
    @InjectRepository(RefreshToken) private refreshTokens: Repository<RefreshToken>,
    @InjectRepository(EmailVerification)
    private emailVerifications: Repository<EmailVerification>,
    @InjectRepository(PasswordReset) private passwordResets: Repository<PasswordReset>,
    @InjectRepository(AuthDevice) private authDevices: Repository<AuthDevice>,
    private jwt: JwtService,
    private mail: MailService,
  ) {}

  /**
   * Starts registration but does NOT finish it. The account is created in
   * `pending_verification`, a six-digit code is emailed, and no tokens are
   * issued until `verifyEmail` (and then a username) completes. The username
   * is deliberately not collected here: picking a public identity is a later
   * step (`setUsername`) that happens only after the email is proven.
   */
  async signup(dto: SignupDto): Promise<{ status: string; email: string }> {
    const email = dto.email.toLowerCase();
    const existing = await this.users.findOne({ where: { email } });

    // A pending account means an earlier signup never finished (often because
    // its code never arrived). Retrying signup must deliver a fresh OTP instead
    // of a 409, otherwise the member is locked out of verification.
    if (existing && existing.status !== UserStatus.PENDING_VERIFICATION) {
      throw new ConflictException('Email already registered');
    }

    const isRetry = !!existing;
    const user =
      existing ??
      this.users.create({
        email,
        passwordHash: await hashPassword(dto.password),
        status: UserStatus.PENDING_VERIFICATION,
      });
    if (isRetry) {
      user.passwordHash = await hashPassword(dto.password);
    }
    await this.users.save(user);

    await this.emailVerifications
      .createQueryBuilder()
      .update()
      .set({ consumedAt: new Date() })
      .where('user_id = :userId AND consumed_at IS NULL', { userId: user.id })
      .execute();

    const otp = generateOtp();
    const verification = await this.emailVerifications.save(
      this.emailVerifications.create({
        userId: user.id,
        otpHash: sha256(otp),
        expiresAt: new Date(Date.now() + OTP_TTL_MS),
      }),
    );

    try {
      await this.deliverVerificationOtp(email, otp);
    } catch (err) {
      // Never leave a half-finished account with a code the member cannot
      // receive: drop the new code so a later signup/resend is a clean retry.
      await this.emailVerifications.delete({ id: verification.id });
      if (!isRetry) await this.users.remove(user);
      throw err;
    }

    return { status: UserStatus.PENDING_VERIFICATION, email };
  }

  async verifyEmail(dto: VerifyEmailDto): Promise<{ registrationToken: string }> {
    const user = await this.users.findOne({
      where: { email: dto.email.toLowerCase() },
    });
    if (!user || user.status !== UserStatus.PENDING_VERIFICATION) {
      throw new BadRequestException('Invalid verification request');
    }
    const verification = await this.emailVerifications.findOne({
      where: { userId: user.id },
      order: { createdAt: 'DESC' },
    });
    if (!verification || verification.consumedAt) {
      throw new BadRequestException('No active verification');
    }
    if (verification.expiresAt < new Date()) {
      throw new BadRequestException('Verification expired');
    }

    // The code is always the primary credential. Older docs called it `code`,
    // and link-style setups may still send `token`, but only a hash that was
    // actually stored can ever match.
    const code = dto.otp ?? dto.code;
    const matches = code
      ? sha256(code) === verification.otpHash
      : !!(dto.token && verification.tokenHash &&
          sha256(dto.token) === verification.tokenHash);
    if (!matches) {
      verification.attempts = (verification.attempts ?? 0) + 1;
      if (verification.attempts >= MAX_OTP_ATTEMPTS) {
        // The code has been guessable for too long: burn it so the user is
        // forced to fetch a fresh one instead of brute-forcing this one.
        verification.consumedAt = new Date();
      }
      await this.emailVerifications.save(verification);
      throw new BadRequestException(
        verification.consumedAt
          ? 'Too many attempts — request a new code'
          : 'Invalid verification code',
      );
    }

    verification.consumedAt = new Date();
    await this.emailVerifications.save(verification);
    user.emailVerifiedAt = new Date();
    user.status = UserStatus.PENDING_USERNAME;
    await this.users.save(user);

    const registrationToken = this.jwt.sign(
      { sub: user.id, purpose: 'username' },
      { secret: process.env.JWT_ACCESS_SECRET, expiresIn: '30m' },
    );
    return { registrationToken };
  }

  /**
   * Mints and emails a fresh verification code. Existing codes for the user
   * are consumed first, so only the newest one can ever be answered.
   * Responds identically whether or not the email has an account awaiting
   * verification, to avoid leaking which addresses are registered.
   */
  async resendVerification(
    dto: ResendVerificationDto,
  ): Promise<{ message: string }> {
    const message = 'If your email needs verifying, a new code was sent';
    const user = await this.users.findOne({
      where: { email: dto.email.toLowerCase() },
    });
    if (!user || user.status !== UserStatus.PENDING_VERIFICATION) {
      return { message };
    }

    await this.emailVerifications
      .createQueryBuilder()
      .update()
      .set({ consumedAt: new Date() })
      .where('user_id = :userId AND consumed_at IS NULL', { userId: user.id })
      .execute();

    const otp = generateOtp();
    const verification = await this.emailVerifications.save(
      this.emailVerifications.create({
        userId: user.id,
        otpHash: sha256(otp),
        expiresAt: new Date(Date.now() + OTP_TTL_MS),
      }),
    );
    try {
      await this.deliverVerificationOtp(user.email, otp);
    } catch (err) {
      await this.emailVerifications.delete(verification.id);
      throw err;
    }
    return { message };
  }

  /**
   * Mail delivery is part of registration, not a best-effort side effect.
   * Failures reach the client as a 503 with an actionable message while the
   * provider error stays in the server log (and in DEBUG_ERRORS mode).
   */
  private deliverVerificationOtp(
    email: string,
    otp: string,
  ): Promise<void> {
    return this.deliverMail(
      () => this.mail.sendVerificationOtp(email, otp),
      email,
      'Verification',
      'We could not send your verification email. Check your email settings and try again.',
    );
  }

  private async deliverMail(
    send: () => Promise<void>,
    email: string,
    kind: string,
    publicMessage: string,
  ): Promise<void> {
    try {
      await send();
    } catch (err) {
      const raw = err instanceof Error ? err.message : String(err);
      const safeDetail = this.sanitizeMailError(raw);
      this.logger.error(`${kind} email to ${email} failed: ${safeDetail}`);
      const clientMessage =
        process.env.DEBUG_ERRORS === 'true'
          ? `${publicMessage} (${safeDetail})`
          : publicMessage;
      throw new ServiceUnavailableException(clientMessage);
    }
  }

  private sanitizeMailError(detail: string): string {
    return detail
      .replace(/x(?:key|smtp)sib-[A-Za-z0-9._-]+/g, '[redacted-key]')
      .replace(/(Bearer\s+)[A-Za-z0-9._-]+/gi, '$1[redacted]')
      .slice(0, 240);
  }

  async setUsername(userId: string, dto: SetUsernameDto): Promise<TokenPair> {
    const err = validateUsername(dto.username);
    if (err) throw new BadRequestException(err);

    const user = await this.users.findOne({ where: { id: userId } });
    if (!user || user.status !== UserStatus.PENDING_USERNAME) {
      throw forbiddenOrBad('Cannot set username');
    }

    const taken = await this.users
      .createQueryBuilder('u')
      .where('LOWER(u.username) = LOWER(:name)', { name: dto.username })
      .getOne();
    if (taken) throw new ConflictException('Username taken');

    user.username = dto.username;
    user.status = UserStatus.ACTIVE;
    await this.users.save(user);
    await this.profiles.save(this.profiles.create({ userId: user.id }));

    const { refreshTokenId: _, ...tokens } = await this.issueTokens(user);
    return tokens;
  }

  async login(dto: LoginDto, deviceInfo?: Record<string, string>): Promise<TokenPair> {
    const user = await this.findForLogin(dto);
    if (!user || !(await verifyPassword(user.passwordHash, dto.password))) {
      throw new UnauthorizedException('Invalid credentials');
    }
    if (user.status === UserStatus.BANNED) {
      throw new ForbiddenException('Account banned');
    }
    if (user.status === UserStatus.SUSPENDED && user.suspendedUntil && user.suspendedUntil > new Date()) {
      throw new ForbiddenException('Account suspended');
    }
    if (user.status === UserStatus.PENDING_VERIFICATION) {
      // Credentials were correct — it is only the email proof that is missing.
      // A machine-readable code lets the app route the user to verification.
      throw new ForbiddenException({
        statusCode: 403,
        message: 'Email not verified',
        code: 'EMAIL_NOT_VERIFIED',
      });
    }
    if (user.status !== UserStatus.ACTIVE) {
      throw new ForbiddenException('Complete registration first');
    }
    const { refreshTokenId: _, ...tokens } = await this.issueTokens(user, deviceInfo);
    return tokens;
  }

  /**
   * Resolves the account for a sign-in attempt. `username` is the primary
   * identifier; `email` is the fallback for someone who has forgotten it.
   *
   * Only one column is ever queried, so a value can never resolve to two
   * different accounts, and an unknown identifier is indistinguishable from a
   * wrong password because `login` throws the same error for both.
   */
  private async findForLogin(dto: LoginDto): Promise<User | null> {
    if (dto.username) {
      return this.users
        .createQueryBuilder('u')
        .where('LOWER(u.username) = LOWER(:name)', {
          name: dto.username.trim(),
        })
        .getOne();
    }
    if (dto.email) {
      return this.users.findOne({ where: { email: dto.email.toLowerCase() } });
    }
    throw new BadRequestException('Enter your username or email');
  }

  /**
   * Returns an unused playful username for the signup picker. Candidates are
   * generated locally and checked against the `LOWER(username)` index, which is
   * the same lookup signup uses, so a name handed out here is genuinely free.
   */
  async suggestUsername(): Promise<{ username: string }> {
    for (let attempt = 0; attempt < 8; attempt += 1) {
      const candidate = buildUsernameCandidate();
      const taken = await this.users
        .createQueryBuilder('u')
        .where('LOWER(u.username) = LOWER(:name)', { name: candidate })
        .getOne();
      if (!taken) return { username: candidate };
    }
    throw new ServiceUnavailableException(
      'Could not suggest a username right now, please try again',
    );
  }

  async refresh(rawRefresh: string): Promise<TokenPair> {
    const hash = sha256(rawRefresh);
    const stored = await this.refreshTokens.findOne({
      where: { tokenHash: hash },
      relations: ['user'],
    });
    if (!stored) throw new UnauthorizedException('Invalid refresh token');
    if (stored.revokedAt) {
      await this.revokeFamily(stored.familyId);
      throw new UnauthorizedException('Refresh token reuse detected');
    }
    if (stored.expiresAt < new Date()) {
      throw new UnauthorizedException('Refresh token expired');
    }

    stored.revokedAt = new Date();
    await this.refreshTokens.save(stored);

    const user = stored.user;
    if (!user || user.status !== UserStatus.ACTIVE) {
      throw new UnauthorizedException('Account inactive');
    }

    const tokens = await this.issueTokens(
      user,
      stored.deviceInfo ?? undefined,
      stored.familyId,
    );
    stored.replacedById = tokens.refreshTokenId;
    await this.refreshTokens.save(stored);
    return {
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      expiresIn: tokens.expiresIn,
    };
  }

  async logout(rawRefresh: string): Promise<void> {
    const hash = sha256(rawRefresh);
    const stored = await this.refreshTokens.findOne({ where: { tokenHash: hash } });
    if (stored && !stored.revokedAt) {
      stored.revokedAt = new Date();
      await this.refreshTokens.save(stored);
    }
  }

  async forgotPassword(dto: ForgotPasswordDto): Promise<{ message: string }> {
    const user = await this.users.findOne({
      where: { email: dto.email.toLowerCase() },
    });
    if (!user) {
      return { message: 'If the email exists, a reset link was sent' };
    }
    const token = randomToken();
    const reset = await this.passwordResets.save(
      this.passwordResets.create({
        userId: user.id,
        tokenHash: sha256(token),
        expiresAt: new Date(Date.now() + 60 * 60 * 1000),
      }),
    );
    try {
      await this.deliverMail(
        () => this.mail.sendPasswordReset(user.email, token),
        user.email,
        'Password reset',
        'We could not send your password reset email. Check your email settings and try again.',
      );
    } catch (err) {
      await this.passwordResets.delete(reset.id);
      throw err;
    }
    return { message: 'If the email exists, a reset link was sent' };
  }

  async resetPassword(dto: ResetPasswordDto): Promise<{ message: string }> {
    const reset = await this.passwordResets.findOne({
      where: { tokenHash: sha256(dto.token) },
    });
    if (!reset || reset.consumedAt || reset.expiresAt < new Date()) {
      throw new BadRequestException('Invalid or expired reset token');
    }
    const user = await this.users.findOne({ where: { id: reset.userId } });
    if (!user) throw new BadRequestException('Invalid reset token');

    user.passwordHash = await hashPassword(dto.newPassword);
    await this.users.save(user);
    reset.consumedAt = new Date();
    await this.passwordResets.save(reset);
    await this.refreshTokens
      .createQueryBuilder()
      .update()
      .set({ revokedAt: new Date() })
      .where('user_id = :userId AND revoked_at IS NULL', { userId: user.id })
      .execute();
    return { message: 'Password updated' };
  }

  async listSessions(userId: string) {
    const tokens = await this.refreshTokens.find({
      where: { userId },
      order: { createdAt: 'DESC' },
    });
    return tokens
      .filter((t) => !t.revokedAt && t.expiresAt > new Date())
      .map((t) => ({
        id: t.id,
        createdAt: t.createdAt,
        expiresAt: t.expiresAt,
        deviceInfo: t.deviceInfo,
      }));
  }

  async revokeSession(userId: string, sessionId: string): Promise<void> {
    const token = await this.refreshTokens.findOne({
      where: { id: sessionId, userId },
    });
    if (token && !token.revokedAt) {
      token.revokedAt = new Date();
      await this.refreshTokens.save(token);
    }
  }

  /**
   * Registers (or re-registers) this install for biometric sign-in. The device
   * secret is random, shown to the client exactly once here, and only ever
   * stored as a hash. The client-generated `dto.id` makes enrollment
   * idempotent: re-enrolling the same install replaces the credential.
   */
  async enrollDevice(
    userId: string,
    dto: EnrollDeviceDto,
  ): Promise<{
    id: string;
    deviceName: string;
    deviceSecret: string;
    createdAt: Date;
  }> {
    const deviceSecret = randomToken(32);
    const credentialHash = sha256(deviceSecret);
    const existing = await this.authDevices.findOne({
      where: { id: dto.id, userId },
    });
    let device: AuthDevice;
    if (existing) {
      existing.deviceName = dto.deviceName;
      existing.credentialHash = credentialHash;
      existing.lastUsedAt = null;
      existing.revokedAt = null;
      device = await this.authDevices.save(existing);
    } else {
      device = await this.authDevices.save(
        this.authDevices.create({
          id: dto.id,
          userId,
          deviceName: dto.deviceName,
          credentialHash,
        }),
      );
    }
    return {
      id: device.id,
      deviceName: device.deviceName,
      deviceSecret,
      createdAt: device.createdAt,
    };
  }

  async listDevices(userId: string) {
    const devices = await this.authDevices.find({
      where: { userId },
      order: { createdAt: 'DESC' },
    });
    return devices.map((d) => ({
      id: d.id,
      deviceName: d.deviceName,
      createdAt: d.createdAt,
      lastUsedAt: d.lastUsedAt,
      revokedAt: d.revokedAt,
    }));
  }

  async revokeDevice(userId: string, deviceId: string): Promise<void> {
    const device = await this.authDevices.findOne({
      where: { id: deviceId, userId },
    });
    if (device && !device.revokedAt) {
      device.revokedAt = new Date();
      await this.authDevices.save(device);
    }
  }

  /**
   * Passwordless sign-in from a device whose biometric unlock was already
   * proven locally. Compare against the stored hash in constant time so a
   * trivially-observable early exit cannot leak byte-by-byte matches.
   */
  async deviceLogin(dto: DeviceLoginDto): Promise<TokenPair> {
    const device = await this.authDevices.findOne({
      where: { id: dto.id },
      relations: ['user'],
    });
    const supplied = sha256(dto.deviceSecret);
    if (
      !device ||
      device.revokedAt ||
      !device.credentialHash ||
      !safeEqual(supplied, device.credentialHash)
    ) {
      throw new UnauthorizedException('Invalid device credentials');
    }
    const user = device.user;
    if (!user || user.status !== UserStatus.ACTIVE) {
      throw new UnauthorizedException('Account inactive');
    }
    device.lastUsedAt = new Date();
    await this.authDevices.save(device);
    const { refreshTokenId: _, ...tokens } = await this.issueTokens(user, {
      deviceId: device.id,
      deviceName: device.deviceName,
      biometric: 'true',
    });
    return tokens;
  }

  private async issueTokens(
    user: User,
    deviceInfo?: Record<string, string>,
    familyId?: string,
  ): Promise<TokenPair & { refreshTokenId: string }> {
    const fid = familyId ?? uuidv4();
    const accessToken = this.jwt.sign(
      { sub: user.id, username: user.username },
      {
        secret: process.env.JWT_ACCESS_SECRET,
        expiresIn: process.env.JWT_ACCESS_TTL ?? '15m',
      },
    );
    const rawRefresh = randomToken(48);
    const entity = await this.refreshTokens.save(
      this.refreshTokens.create({
        userId: user.id,
        tokenHash: sha256(rawRefresh),
        familyId: fid,
        expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        deviceInfo: deviceInfo ?? null,
      }),
    );
    return {
      accessToken,
      refreshToken: rawRefresh,
      expiresIn: process.env.JWT_ACCESS_TTL ?? '15m',
      refreshTokenId: entity.id,
    };
  }

  private async revokeFamily(familyId: string): Promise<void> {
    await this.refreshTokens
      .createQueryBuilder()
      .update()
      .set({ revokedAt: new Date() })
      .where('family_id = :familyId AND revoked_at IS NULL', { familyId })
      .execute();
  }
}

function forbiddenOrBad(msg: string): BadRequestException | ForbiddenException {
  return new BadRequestException(msg);
}

/** Constant-time string comparison, so hash checks do not leak via early exit. */
function safeEqual(a: string, b: string): boolean {
  const left = Buffer.from(a);
  const right = Buffer.from(b);
  return left.length === right.length && timingSafeEqual(left, right);
}
