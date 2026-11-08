import { MigrationInterface, QueryRunner } from 'typeorm';

export class UserPreferences1730400000000 implements MigrationInterface {
  name = 'UserPreferences1730400000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "user_preferences" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL,
        "topics" jsonb NOT NULL DEFAULT '[]',
        "onboarding_completed_at" TIMESTAMPTZ,
        CONSTRAINT "PK_user_preferences" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_user_preferences_user" UNIQUE ("user_id"),
        CONSTRAINT "FK_user_preferences_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_user_preferences_topics" ON "user_preferences" USING gin ("topics")`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_user_preferences_topics"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "user_preferences"`);
  }
}
