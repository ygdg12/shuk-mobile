import { MigrationInterface, QueryRunner } from 'typeorm';

export class UserProfileBanner1731400000000 implements MigrationInterface {
  name = 'UserProfileBanner1731400000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TABLE "user_profiles" ADD "banner_url" character varying(512)`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`ALTER TABLE "user_profiles" DROP COLUMN "banner_url"`);
  }
}
