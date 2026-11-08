import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Admin console support tables.
 *
 * `admin_users` shipped with the initial schema; the audit log, platform
 * settings and IP blocklist tables complete the admin backend so that the
 * console can record every action without a dedicated server.
 */
export class AdminTables1731000000000 implements MigrationInterface {
  name = 'AdminTables1731000000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "admin_audit_logs" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "admin_user_id" uuid NOT NULL,
        "action" varchar(64) NOT NULL,
        "target_type" varchar(64),
        "target_id" uuid,
        "before" jsonb,
        "after" jsonb,
        "ip_address" varchar(45)
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_admin_audit_logs_created_at" ON "admin_audit_logs" ("created_at")`,
    );

    await queryRunner.query(`
      CREATE TABLE "platform_settings" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "key" varchar(128) NOT NULL UNIQUE,
        "value" jsonb NOT NULL
      )
    `);

    await queryRunner.query(`
      CREATE TABLE "ip_blocklist" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "cidr" varchar(64) NOT NULL,
        "reason" text
      )
    `);
    await queryRunner.query(
      `CREATE UNIQUE INDEX "IDX_ip_blocklist_cidr" ON "ip_blocklist" ("cidr")`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_ip_blocklist_cidr"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "ip_blocklist"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "platform_settings"`);
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_admin_audit_logs_created_at"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "admin_audit_logs"`);
  }
}