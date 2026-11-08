import { MigrationInterface, QueryRunner } from 'typeorm';

export class Phase4Through61730300000000 implements MigrationInterface {
  name = 'Phase4Through61730300000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TYPE "notification_type_enum" AS ENUM(
        'comment_reply','post_comment','content_removed','ban_applied','room_invite','report_outcome'
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "notifications" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "type" "notification_type_enum" NOT NULL,
        "payload" jsonb NOT NULL,
        "read_at" TIMESTAMPTZ
      )
    `);
    await queryRunner.query(`CREATE INDEX "IDX_notifications_user" ON "notifications" ("user_id", "created_at" DESC)`);

    await queryRunner.query(`
      CREATE TABLE "notification_settings" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "type" varchar(64) NOT NULL,
        "enabled" boolean NOT NULL DEFAULT true,
        UNIQUE ("user_id", "type")
      )
    `);

    await queryRunner.query(`
      CREATE TYPE "report_target_enum" AS ENUM('post','comment','user','room_message')
    `);
    await queryRunner.query(`
      CREATE TYPE "report_reason_enum" AS ENUM(
        'spam','harassment','hate','sexual','violence','misinformation','illegal','other'
      )
    `);
    await queryRunner.query(`
      CREATE TYPE "report_status_enum" AS ENUM('open','resolved','escalated')
    `);
    await queryRunner.query(`
      CREATE TABLE "reports" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "reporter_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "target_type" "report_target_enum" NOT NULL,
        "target_id" uuid NOT NULL,
        "reason" "report_reason_enum" NOT NULL,
        "details" text,
        "status" "report_status_enum" NOT NULL DEFAULT 'open',
        "community_id" uuid,
        UNIQUE ("reporter_id", "target_type", "target_id")
      )
    `);

    await queryRunner.query(`
      CREATE TABLE "moderation_actions" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "moderator_id" uuid NOT NULL,
        "community_id" uuid NOT NULL,
        "action" varchar(64) NOT NULL,
        "target_type" varchar(32) NOT NULL,
        "target_id" uuid NOT NULL,
        "reason" text
      )
    `);

    await queryRunner.query(`
      CREATE TYPE "room_status_enum" AS ENUM('pending_invite','active','awaiting_continue','destroyed')
    `);
    await queryRunner.query(`
      CREATE TYPE "lo_key_status_enum" AS ENUM('available','consumed','revoked')
    `);
    await queryRunner.query(`
      CREATE TYPE "payment_status_enum" AS ENUM('pending','completed','failed','refunded')
    `);

    await queryRunner.query(`
      CREATE TABLE "lo_key_packages" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "name" varchar(120) NOT NULL,
        "price_cents" int NOT NULL,
        "quantity" int NOT NULL DEFAULT 1,
        "active" boolean NOT NULL DEFAULT true
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "payments" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "package_id" uuid NOT NULL REFERENCES "lo_key_packages"("id"),
        "amount_cents" int NOT NULL,
        "status" "payment_status_enum" NOT NULL DEFAULT 'pending',
        "provider_ref" varchar(128) NOT NULL UNIQUE
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "lo_keys" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "owner_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "payment_id" uuid REFERENCES "payments"("id"),
        "status" "lo_key_status_enum" NOT NULL DEFAULT 'available',
        "consumed_at" TIMESTAMPTZ,
        "room_id" uuid
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "rooms" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "creator_id" uuid NOT NULL REFERENCES "users"("id"),
        "status" "room_status_enum" NOT NULL DEFAULT 'pending_invite',
        "lo_key_id" uuid NOT NULL REFERENCES "lo_keys"("id")
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "room_participants" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "room_id" uuid NOT NULL REFERENCES "rooms"("id") ON DELETE CASCADE,
        "user_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "left_at" TIMESTAMPTZ,
        UNIQUE ("room_id", "user_id")
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "room_invitations" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "room_id" uuid NOT NULL REFERENCES "rooms"("id") ON DELETE CASCADE,
        "token_hash" varchar(128) NOT NULL UNIQUE,
        "expires_at" TIMESTAMPTZ NOT NULL,
        "consumed_at" TIMESTAMPTZ
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "messages" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "room_id" uuid NOT NULL REFERENCES "rooms"("id") ON DELETE CASCADE,
        "sender_id" uuid NOT NULL REFERENCES "users"("id"),
        "ciphertext" text NOT NULL
      )
    `);
    await queryRunner.query(`CREATE INDEX "IDX_messages_room" ON "messages" ("room_id", "created_at")`);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE IF EXISTS "messages"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "room_invitations"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "room_participants"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "rooms"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "lo_keys"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "payments"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "lo_key_packages"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "moderation_actions"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "reports"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "notification_settings"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "notifications"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "payment_status_enum"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "lo_key_status_enum"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "room_status_enum"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "report_status_enum"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "report_reason_enum"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "report_target_enum"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "notification_type_enum"`);
  }
}
