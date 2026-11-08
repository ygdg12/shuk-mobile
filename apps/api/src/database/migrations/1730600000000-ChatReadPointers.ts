import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Unread counts need somewhere to count from.
 *
 * Direct messages already have `dm_messages.read_at`; rooms had no notion of
 * "seen" at all, because a `Message` is only addressed to the room rather than
 * to each reader. A per-member read pointer is the cheaper answer: one row per
 * member instead of one read flag per (message, member) pair.
 */
export class ChatReadPointers1730600000000 implements MigrationInterface {
  name = 'ChatReadPointers1730600000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TABLE "room_participants" ADD COLUMN "last_read_at" TIMESTAMPTZ`,
    );
    // Existing members start at "now". There is no way to recover who read
    // what before this column existed, and lighting up every historic message
    // as unread would be worse than quietly treating history as read.
    await queryRunner.query(
      `UPDATE "room_participants" SET "last_read_at" = now() WHERE "left_at" IS NULL`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `ALTER TABLE "room_participants" DROP COLUMN "last_read_at"`,
    );
  }
}
