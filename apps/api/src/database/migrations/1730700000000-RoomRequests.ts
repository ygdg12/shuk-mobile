import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Rooms become a two-party decision.
 *
 * A room used to spring into existence the moment one member asked for it.
 * The requester now files a `room_requests` row instead, and only the invitee's
 * acceptance runs the actual room creation — so nothing but this proposal
 * exists in between, and a decline leaves the pair with nothing to clean up.
 */
export class RoomRequests1730700000000 implements MigrationInterface {
  name = 'RoomRequests1730700000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      `CREATE TYPE "room_request_status_enum" AS ENUM ('pending','accepted','declined')`,
    );
    await queryRunner.query(`
      CREATE TABLE "room_requests" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "requester_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "invitee_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "name" varchar(200) NOT NULL,
        "description" text,
        "is_private" boolean NOT NULL DEFAULT true,
        "lo_key_id" uuid REFERENCES "lo_keys"("id") ON DELETE SET NULL,
        "status" "room_request_status_enum" NOT NULL DEFAULT 'pending',
        "resolved_at" TIMESTAMPTZ
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_room_requests_invitee" ON "room_requests" ("invitee_id", "status")`,
    );
    await queryRunner.query(
      `CREATE INDEX "IDX_room_requests_requester" ON "room_requests" ("requester_id", "status")`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_room_requests_requester"`);
    await queryRunner.query(`DROP INDEX IF EXISTS "IDX_room_requests_invitee"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "room_requests"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "room_request_status_enum"`);
  }
}
