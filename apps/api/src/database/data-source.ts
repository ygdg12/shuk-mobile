import { config } from 'dotenv';
import { resolve } from 'path';
import { DataSource } from 'typeorm';
import { ALL_ENTITIES } from '@shuk/shared';
import { MIGRATIONS } from './migrations';

config({ path: resolve(__dirname, '../../../../.env') });

const databaseUrl = process.env.DATABASE_URL?.trim();
const sslValue = process.env.DATABASE_SSL?.trim().toLowerCase();
const isProduction = process.env.NODE_ENV === 'production';
const ssl =
  sslValue === 'false' || sslValue === '0' || sslValue === 'off'
    ? false
    : sslValue === 'true' || sslValue === 'require' || sslValue === '1'
      ? { rejectUnauthorized: false }
      : isProduction && databaseUrl
        ? { rejectUnauthorized: false }
        : undefined;

export default new DataSource({
  type: 'postgres',
  ...(databaseUrl
    ? { url: databaseUrl }
    : {
        host: process.env.POSTGRES_HOST ?? 'localhost',
        port: Number(process.env.POSTGRES_PORT ?? 5432),
        username: process.env.POSTGRES_USER ?? 'shuk',
        password: process.env.POSTGRES_PASSWORD ?? 'shuk_dev_password',
        database: process.env.POSTGRES_DB ?? 'shuk',
      }),
  ssl,
  entities: ALL_ENTITIES,
  migrations: MIGRATIONS,
});
