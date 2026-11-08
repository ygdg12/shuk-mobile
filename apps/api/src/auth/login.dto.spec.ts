import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { LoginDto } from './dto/auth.dto';

/** Mirrors the global ValidationPipe config in main.ts. */
async function errorsFor(body: Record<string, unknown>): Promise<string[]> {
  const dto = plainToInstance(LoginDto, body);
  const errors = await validate(dto, {
    whitelist: true,
    forbidNonWhitelisted: true,
  });
  return errors.flatMap((e) => Object.values(e.constraints ?? {}));
}

describe('LoginDto', () => {
  it('accepts a username plus password', async () => {
    await expect(
      errorsFor({ username: 'happy_tiger_482', password: 'secret123' }),
    ).resolves.toEqual([]);
  });

  it('accepts an email plus password, so a forgotten username is recoverable', async () => {
    await expect(
      errorsFor({ email: 'alice@example.com', password: 'secret123' }),
    ).resolves.toEqual([]);
  });

  it('rejects a username with characters outside the allowed set', async () => {
    const errors = await errorsFor({
      username: 'alice@example.com',
      password: 'secret123',
    });
    expect(errors).toHaveLength(1);
    expect(errors[0]).toContain('username');
  });

  it('rejects a malformed email', async () => {
    const errors = await errorsFor({
      email: 'not-an-email',
      password: 'secret123',
    });
    expect(errors).toHaveLength(1);
    expect(errors[0]).toContain('email');
  });

  it('requires a password', async () => {
    const errors = await errorsFor({ username: 'alice' });
    expect(errors).toHaveLength(1);
    expect(errors[0]).toContain('password');
  });

  it('does not impose the 8-character password minimum at sign-in', async () => {
    // Login only verifies the stored hash; length is a signup-time concern,
    // and rejecting here would leak nothing but block legacy accounts.
    await expect(
      errorsFor({ username: 'alice', password: 'x' }),
    ).resolves.toEqual([]);
  });
});