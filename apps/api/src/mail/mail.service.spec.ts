import * as nodemailer from 'nodemailer';
import { MailService } from './mail.service';

jest.mock('nodemailer', () => ({
  createTransport: jest.fn(),
}));

const createTransportMock = nodemailer.createTransport as jest.Mock;

describe('MailService', () => {
  const keys = [
    'BREVO_API_KEY',
    'BREVO_API_URL',
    'BREVO_SENDER_EMAIL',
    'BREVO_SENDER_NAME',
    'MAIL_FROM',
    'SMTP_HOST',
    'SMTP_PORT',
    'SMTP_SECURE',
    'SMTP_USER',
    'SMTP_PASS',
    'RENDER',
    'RENDER_SERVICE_ID',
  ];
  const saved = new Map<string, string | undefined>();

  beforeEach(() => {
    createTransportMock.mockReset();
    for (const key of keys) {
      saved.set(key, process.env[key]);
      delete process.env[key];
    }
  });

  afterEach(() => {
    for (const [key, value] of saved) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
    jest.restoreAllMocks();
  });

  it('sends the OTP through Brevo REST with a parsed, verified sender', async () => {
    process.env.BREVO_API_KEY = 'test-key';
    process.env.BREVO_SENDER_EMAIL = 'Shuk <noreply@shuk.example>';
    const fetchMock = jest
      .fn()
      .mockResolvedValue({ ok: true, text: async () => '' });
    global.fetch = fetchMock as unknown as typeof fetch;

    await new MailService().sendVerificationOtp('member@example.com', '123456');

    expect(fetchMock).toHaveBeenCalledTimes(1);
    const [url, init] = fetchMock.mock.calls[0] as [string, RequestInit];
    expect(url).toBe('https://api.brevo.com/v3/smtp/email');
    expect((init.headers as Record<string, string>)['api-key']).toBe(
      'test-key',
    );
    const body = JSON.parse(init.body as string);
    expect(body.sender).toEqual({
      name: 'Shuk',
      email: 'noreply@shuk.example',
    });
    expect(body.to).toEqual([{ email: 'member@example.com' }]);
    expect(body.textContent).toContain('123456');
    expect(body.htmlContent).toContain('123456');
  });

  it('fails fast instead of silently dropping mail with an unverified sender', async () => {
    process.env.BREVO_API_KEY = 'test-key';
    process.env.MAIL_FROM = 'Shuk <noreply@shuk.local>';
    const fetchMock = jest.fn();
    global.fetch = fetchMock as unknown as typeof fetch;

    await expect(
      new MailService().sendVerificationOtp('member@example.com', '123456'),
    ).rejects.toThrow(/verified sender/);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('surfaces a rejected Brevo response to the caller', async () => {
    process.env.BREVO_API_KEY = 'test-key';
    process.env.BREVO_SENDER_EMAIL = 'noreply@shuk.example';
    global.fetch = jest.fn().mockResolvedValue({
      ok: false,
      status: 401,
      text: async () => 'Unauthorized',
    }) as unknown as typeof fetch;

    await expect(
      new MailService().sendVerificationOtp('member@example.com', '123456'),
    ).rejects.toThrow(/Brevo API 401/);
  });

  it('strips surrounding quotes copied from env files in MAIL_FROM', async () => {
    process.env.BREVO_API_KEY = '"xkeysib-quoted-key"';
    process.env.MAIL_FROM = '"Shuk <noreply@shuk.example>"';
    const fetchMock = jest
      .fn()
      .mockResolvedValue({ ok: true, text: async () => '' });
    global.fetch = fetchMock as unknown as typeof fetch;

    await new MailService().sendVerificationOtp('member@example.com', '654321');

    const [, init] = fetchMock.mock.calls[0] as [string, RequestInit];
    expect((init.headers as Record<string, string>)['api-key']).toBe(
      'xkeysib-quoted-key',
    );
    const body = JSON.parse(init.body as string);
    expect(body.sender).toEqual({
      name: 'Shuk',
      email: 'noreply@shuk.example',
    });
  });

  it('prefers Brevo SMTP port 2525 directly when running on Render', async () => {
    process.env.RENDER = 'true';
    process.env.SMTP_HOST = 'smtp-relay.brevo.com';
    process.env.SMTP_PORT = '587';
    process.env.SMTP_USER = 'smtp-user';
    process.env.SMTP_PASS = 'smtp-pass';
    process.env.MAIL_FROM = '"Shuk <noreply@shuk.example>"';

    const sendMail = jest.fn().mockResolvedValue({});
    createTransportMock.mockReturnValue({ sendMail });

    await new MailService().sendVerificationOtp('member@example.com', '123456');

    expect(createTransportMock).toHaveBeenCalledTimes(1);
    expect(createTransportMock).toHaveBeenCalledWith(
      expect.objectContaining({
        host: 'smtp-relay.brevo.com',
        port: 2525,
        secure: false,
      }),
    );
    expect(sendMail).toHaveBeenCalledTimes(1);
  });

  it('falls back to Brevo SMTP port 2525 when port 587 times out', async () => {
    process.env.SMTP_HOST = 'smtp-relay.brevo.com';
    process.env.SMTP_PORT = '587';
    process.env.SMTP_USER = 'smtp-user';
    process.env.SMTP_PASS = 'smtp-pass';
    process.env.MAIL_FROM = 'noreply@shuk.example';

    const primarySend = jest
      .fn()
      .mockRejectedValue(
        Object.assign(new Error('Connection timeout'), { code: 'ETIMEDOUT' }),
      );
    const fallbackSend = jest.fn().mockResolvedValue({});
    createTransportMock
      .mockReturnValueOnce({ sendMail: primarySend })
      .mockReturnValueOnce({ sendMail: fallbackSend });

    await new MailService().sendVerificationOtp('member@example.com', '123456');

    expect(createTransportMock).toHaveBeenNthCalledWith(
      1,
      expect.objectContaining({ port: 587 }),
    );
    expect(createTransportMock).toHaveBeenNthCalledWith(
      2,
      expect.objectContaining({ port: 2525, secure: false }),
    );
    expect(primarySend).toHaveBeenCalledTimes(1);
    expect(fallbackSend).toHaveBeenCalledTimes(1);
  });

  it('does not retry on port 2525 when primary SMTP rejects authentication', async () => {
    process.env.SMTP_HOST = 'smtp-relay.brevo.com';
    process.env.SMTP_PORT = '587';
    process.env.SMTP_USER = 'smtp-user';
    process.env.SMTP_PASS = 'smtp-pass';
    process.env.MAIL_FROM = 'noreply@shuk.example';

    const primarySend = jest
      .fn()
      .mockRejectedValue(
        new Error('Invalid login: 525 5.7.1 Unauthorized IP address'),
      );
    const fallbackSend = jest.fn().mockResolvedValue({});
    createTransportMock
      .mockReturnValueOnce({ sendMail: primarySend })
      .mockReturnValueOnce({ sendMail: fallbackSend });

    await expect(
      new MailService().sendVerificationOtp('member@example.com', '123456'),
    ).rejects.toThrow(/525 5\.7\.1 Unauthorized IP/);
    expect(fallbackSend).not.toHaveBeenCalled();
  });

  it('explains when an xsmtpsib- SMTP key is placed in BREVO_API_KEY without SMTP_HOST', async () => {
    process.env.BREVO_API_KEY = 'xsmtpsib-test-smtp-key';
    process.env.BREVO_SENDER_EMAIL = 'noreply@shuk.example';
    const fetchMock = jest.fn();
    global.fetch = fetchMock as unknown as typeof fetch;

    await expect(
      new MailService().sendVerificationOtp('member@example.com', '123456'),
    ).rejects.toThrow(/SMTP key \(xsmtpsib-/);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('routes through SMTP when BREVO_API_KEY holds xsmtpsib- alongside SMTP_HOST and SMTP_USER', async () => {
    process.env.BREVO_API_KEY = 'xsmtpsib-test-smtp-key';
    process.env.SMTP_HOST = 'smtp-relay.brevo.com';
    process.env.SMTP_PORT = '2525';
    process.env.SMTP_USER = 'smtp-user@smtp-brevo.com';
    process.env.MAIL_FROM = 'noreply@shuk.example';

    const sendMail = jest.fn().mockResolvedValue({});
    createTransportMock.mockReturnValue({ sendMail });
    const fetchMock = jest.fn();
    global.fetch = fetchMock as unknown as typeof fetch;

    await new MailService().sendVerificationOtp('member@example.com', '123456');

    expect(fetchMock).not.toHaveBeenCalled();
    expect(createTransportMock).toHaveBeenCalledWith(
      expect.objectContaining({
        host: 'smtp-relay.brevo.com',
        port: 2525,
        auth: {
          user: 'smtp-user@smtp-brevo.com',
          pass: 'xsmtpsib-test-smtp-key',
        },
      }),
    );
    expect(sendMail).toHaveBeenCalledTimes(1);
  });
});
