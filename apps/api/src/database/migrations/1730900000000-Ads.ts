import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Home-screen promotional slides shown in the mobile carousel.
 *
 * The client fetches the active set and auto-advances using each slide's own
 * `duration_seconds`. Images are stored in object storage; the row keeps the
 * key and a public URL.
 */
export class Ads1730900000000 implements MigrationInterface {
  name = 'Ads1730900000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "ads" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "title" varchar(140) NOT NULL,
        "subtitle" text,
        "image_key" varchar(512),
        "image_url" varchar(1024),
        "link_url" varchar(1024),
        "duration_seconds" integer NOT NULL DEFAULT 4,
        "sort_order" integer NOT NULL DEFAULT 0,
        "active" boolean NOT NULL DEFAULT true
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_ads_active_order" ON "ads" USING btree ("active", "sort_order")`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_ads_active_order"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "ads"`);
  }
}