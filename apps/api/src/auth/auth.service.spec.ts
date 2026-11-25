import { ConflictException } from '@nestjs/common';
import { UserStatus } from '@shuk/shared';
import type { Repository } from 'typeorm';
import { AuthService } from './auth.service';
import { MailService } from '../mail/mail.service';

function fakeRepo<T extends object>() {
  const qb = {
    update: jest.fn().mockReturnThis(),
    set: jest.fn().mockReturnThis(),
    where: jest.fn().mockReturnThis(),
    execute: jest.fn().mockResolvedValue({ affected: 0 }),
  };
  return {
    findOne: jest.fn(),
    create: jest.fn((value) => ({ id: 'user-1', ...value })),
    save: jest.fn(async (value) => value),
    remove: jest.fn(async (value) => value),
    delete: jest.fn(),
    createQueryBuilder: jest.fn(() => qb),
    qb,
  };
}

function setup(existing: Record<string, unknown> | null) {
  const users = fakeRepo<any>();
  const verifications = fakeRepo<any>();
  const mail = { sendVerificationOtp: jest.fn().mockResolvedValue(undefined) };
  users.findOne.mockResolvedValue(existing);

  const service = new AuthService(
    users as unknown as Repository<any>,
    fakeRepo<any>() as unknown as Repository<any>,
    fakeRepo<any>() as unknown as Repository<any>,
    verifications as unknown as Repository<any>,
    fakeRepo<any>() as unknown as Repository<any>,
    fakeRepo<any>() as unknown as Repository<any>,
    { sign: jest.fn() } as never,
    mail as unknown as MailService,
  );
  return { service, users, verifications, mail };
}

describe('AuthService.signup', () => {
  it('sends a fresh OTP when retrying a pending verification', async () => {
    const { service, users, verifications, mail } = setup({
      id: 'user-1',
      email: 'member@example.com',
      status: UserStatus.PENDING_VERIFICATION,
      passwordHash: 'old-hash',
    });

    await expect(
      service.signup({ email: 'Member@Example.com', password: 'secret123' }),
    ).resolves.toEqual({
      status: UserStatus.PENDING_VERIFICATION,
      email: 'member@example.com',
    });

    expect(users.remove).not.toHaveBeenCalled();
    expect(users.save).toHaveBeenCalledWith(
      expect.objectContaining({ passwordHash: expect.not.stringMatching('old-hash') }),
    );
    expect(verifications.qb.execute).toHaveBeenCalled();
    expect(verifications.save).toHaveBeenCalledWith(
      expect.objectContaining({ userId: 'user-1', otpHash: expect.any(String) }),
    );
    expect(mail.sendVerificationOtp).toHaveBeenCalledWith(
      'member@example.com',
      expect.stringMatching(/^\d{6}$/),
    );
  });

  it('still rejects an email that already has a completed account', async () => {
    const { service, mail } = setup({
      id: 'user-1',
      email: 'member@example.com',
      status: UserStatus.ACTIVE,
    });

    await expect(
      service.signup({ email: 'member@example.com', password: 'secret123' }),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(mail.sendVerificationOtp).not.toHaveBeenCalled();
  });

  it('keeps the pending account on mail failure so a retry can resend', async () => {
    const { service, users, verifications, mail } = setup({
      id: 'user-1',
      email: 'member@example.com',
      status: UserStatus.PENDING_VERIFICATION,
    });
    mail.sendVerificationOtp.mockRejectedValue(new Error('Brevo API 401'));

    await expect(
      service.signup({ email: 'member@example.com', password: 'secret123' }),
    ).rejects.toThrow(/verification email/);

    expect(users.remove).not.toHaveBeenCalled();
    expect(verifications.delete).toHaveBeenCalled();
  });
});
