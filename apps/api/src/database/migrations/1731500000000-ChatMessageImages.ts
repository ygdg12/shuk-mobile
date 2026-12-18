import { MigrationInterface, QueryRunner } from 'typeorm';

export class ChatMessageImages1731500000000 implements MigrationInterface {
  name = 'ChatMessageImages1731500000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TABLE "messages" ADD "image_url" character varying(2048)`,
    );
    await queryRunner.query(
      `ALTER TABLE "dm_messages" ADD "image_url" character varying(2048)`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`ALTER TABLE "dm_messages" DROP COLUMN "image_url"`);
    await queryRunner.query(`ALTER TABLE "messages" DROP COLUMN "image_url"`);
  }
}
