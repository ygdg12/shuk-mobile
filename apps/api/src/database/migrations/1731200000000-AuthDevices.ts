import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Stores devices enrolled for biometric / passwordless sign-in.
 *
 * The client generates the id at enrollment so that re-enrolling the same
 * install updates the credential in place instead of accruing orphaned rows.
 * Only a sha256 of the device secret is kept; the plaintext is returned to the
 * client exactly once and never stored by the server.
 */
export class AuthDevices1731200000000 implements MigrationInterface {
  name = 'AuthDevices1731200000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "auth_devices" (
        "id" uuid PRIMARY KEY,
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "device_name" varchar(120) NOT NULL,
        "credential_hash" varchar(128) NOT NULL,
        "last_used_at" TIMESTAMPTZ,
        "revoked_at" TIMESTAMPTZ
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_auth_devices_user" ON "auth_devices" ("user_id")`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_auth_devices_user"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "auth_devices"`);
  }
}