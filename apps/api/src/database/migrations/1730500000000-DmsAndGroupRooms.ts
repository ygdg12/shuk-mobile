import { MigrationInterface, QueryRunner } from 'typeorm';

export class DmsAndGroupRooms1730500000000 implements MigrationInterface {
  name = 'DmsAndGroupRooms1730500000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE "rooms"
        ADD COLUMN "name" varchar(200)
    `);
    await queryRunner.query(`
      UPDATE "rooms" SET "name" = 'Room' WHERE "name" IS NULL
    `);
    await queryRunner.query(`
      ALTER TABLE "rooms"
        ALTER COLUMN "name" SET NOT NULL,
        ALTER COLUMN "lo_key_id" DROP NOT NULL
    `);
    await queryRunner.query(`ALTER TABLE "rooms" ADD COLUMN "description" text`);
    await queryRunner.query(
      `ALTER TABLE "rooms" ADD COLUMN "is_private" boolean NOT NULL DEFAULT true`,
    );
    await queryRunner.query(
      `ALTER TABLE "rooms" ADD COLUMN "last_activity_at" TIMESTAMPTZ NOT NULL DEFAULT now()`,
    );
    await queryRunner.query(
      `ALTER TABLE "rooms" ADD COLUMN "auto_delete_at" TIMESTAMPTZ NOT NULL DEFAULT (now() + interval '1 day')`,
    );
    await queryRunner.query(
      `CREATE INDEX "IDX_rooms_auto_delete" ON "rooms" ("auto_delete_at")`,
    );

    await queryRunner.query(`CREATE TYPE "room_role_enum" AS ENUM ('owner','member')`);
    await queryRunner.query(`
      ALTER TABLE "room_participants"
        ADD COLUMN "role" "room_role_enum" NOT NULL DEFAULT 'member'
    `);
    await queryRunner.query(`
      UPDATE "room_participants" p
      SET "role" = 'owner'
      FROM "rooms" r
      WHERE p."room_id" = r."id" AND p."user_id" = r."creator_id"
    `);

    await queryRunner.query(`
      CREATE TABLE "conversations" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user1_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "user2_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "last_message_at" TIMESTAMPTZ,
        UNIQUE ("user1_id", "user2_id"),
        CHECK ("user1_id" < "user2_id")
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_conversations_user1" ON "conversations" ("user1_id", "last_message_at" DESC)`,
    );
    await queryRunner.query(
      `CREATE INDEX "IDX_conversations_user2" ON "conversations" ("user2_id", "last_message_at" DESC)`,
    );

    await queryRunner.query(`
      CREATE TABLE "dm_messages" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "conversation_id" uuid NOT NULL REFERENCES "conversations"("id") ON DELETE CASCADE,
        "sender_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "ciphertext" text NOT NULL,
        "read_at" TIMESTAMPTZ
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_dm_messages_conversation" ON "dm_messages" ("conversation_id", "created_at")`,
    );

    await queryRunner.query(`
      ALTER TYPE "notification_type_enum" ADD VALUE IF NOT EXISTS 'dm_message'
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE IF EXISTS "dm_messages"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "conversations"`);
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_rooms_auto_delete"`);
    await queryRunner.query(`ALTER TABLE "room_participants" DROP COLUMN "role"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "room_role_enum"`);
    await queryRunner.query(`ALTER TABLE "rooms" DROP COLUMN "auto_delete_at"`);
    await queryRunner.query(`ALTER TABLE "rooms" DROP COLUMN "last_activity_at"`);
    await queryRunner.query(`ALTER TABLE "rooms" DROP COLUMN "is_private"`);
    await queryRunner.query(`ALTER TABLE "rooms" DROP COLUMN "description"`);
    await queryRunner.query(`ALTER TABLE "rooms" DROP COLUMN "name"`);
  }
}