import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Adds a failed-attempt counter to email verifications.
 *
 * OTP guessing is otherwise only bounded by the route throttle; a per-code
 * counter means the code self-destructs after a handful of wrong guesses and
 * the user simply requests a new one.
 */
export class EmailVerificationAttempts1731100000000
  implements MigrationInterface
{
  name = 'EmailVerificationAttempts1731100000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TABLE "email_verifications" ADD COLUMN "attempts" integer NOT NULL DEFAULT 0`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TABLE "email_verifications" DROP COLUMN IF EXISTS "attempts"`,
    );
  }
}