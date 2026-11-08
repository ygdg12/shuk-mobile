import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Stores the FCM registration tokens belonging to each member.
 *
 * Push delivery needs to reach every install a member is signed in on, and a
 * token can rotate at any time, so rows are keyed by the token itself: a
 * re-register updates in place and FCM's `unregistered` responses prune the
 * rest.
 */
export class DeviceTokens1730800000000 implements MigrationInterface {
  name = 'DeviceTokens1730800000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "device_tokens" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "token" varchar(512) NOT NULL,
        "platform" varchar(16) NOT NULL DEFAULT 'android',
        UNIQUE ("token")
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_device_tokens_user" ON "device_tokens" ("user_id")`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_device_tokens_user"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "device_tokens"`);
  }
}
