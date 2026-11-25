import { MailService } from './mail.service';

describe('MailService', () => {
  const keys = [
    'BREVO_API_KEY',
    'BREVO_API_URL',
    'BREVO_SENDER_EMAIL',
    'BREVO_SENDER_NAME',
    'MAIL_FROM',
    'SMTP_HOST',
  ];
  const saved = new Map<string, string | undefined>();

  beforeEach(() => {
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
});
