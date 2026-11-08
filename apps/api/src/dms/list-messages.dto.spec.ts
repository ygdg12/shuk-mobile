import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { ListMessagesDto as DmListMessagesDto } from './dms.controller';
import { ListMessagesDto as RoomListMessagesDto } from '../rooms/rooms.controller';

type Ctor<T> = new () => T;

/** Mirrors the global ValidationPipe config in main.ts. */
async function errorsFor<T extends object>(
  ctor: Ctor<T>,
  query: Record<string, unknown>,
): Promise<{ errors: string[]; dto: T }> {
  const dto = plainToInstance(ctor, query);
  const errors = await validate(dto, {
    whitelist: true,
    forbidNonWhitelisted: true,
  });
  return {
    errors: errors.flatMap((e) => Object.values(e.constraints ?? {})),
    dto,
  };
}

describe('DM ListMessagesDto (query params reach the pipe as strings)', () => {
  it('accepts ?take=100 by converting it to a number', async () => {
    const { errors, dto } = await errorsFor(DmListMessagesDto, {
      take: '100',
      before: '2026-10-01T00:00:00.000Z',
    });
    expect(errors).toEqual([]);
    expect(dto.take).toBe(100);
    expect(dto.before).toBe('2026-10-01T00:00:00.000Z');
  });

  it('accepts an omitted take, which the controller defaults to 50', async () => {
    const { errors } = await errorsFor(DmListMessagesDto, {});
    expect(errors).toEqual([]);
  });

  it('rejects a non-numeric take', async () => {
    const { errors } = await errorsFor(DmListMessagesDto, { take: 'lots' });
    // Every take validator fails on the resulting NaN.
    expect(errors.length).toBeGreaterThan(0);
    expect(errors.join(' ')).toContain('take');
  });

  it('rejects a take above the 200 cap', async () => {
    const { errors } = await errorsFor(DmListMessagesDto, { take: '99999' });
    expect(errors).toHaveLength(1);
    expect(errors[0]).toContain('take');
  });
});

describe('room ListMessagesDto', () => {
  it('accepts ?take=200 within the room cap of 500', async () => {
    const { errors, dto } = await errorsFor(RoomListMessagesDto, {
      take: '200',
    });
    expect(errors).toEqual([]);
    expect(dto.take).toBe(200);
  });

  it('rejects a take above the 500 cap', async () => {
    const { errors } = await errorsFor(RoomListMessagesDto, {
      take: '501',
    });
    expect(errors).toHaveLength(1);
    expect(errors[0]).toContain('take');
  });
});
