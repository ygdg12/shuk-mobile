import { MigrationInterface, QueryRunner } from 'typeorm';

/**
 * Invite links for communities.
 *
 * A private community cannot be joined openly, so the only way in is a token
 * a moderator hands out. The raw token is never stored - only its hash - and a
 * row is revoked by deleting it.
 */
export class CommunityInvitations1731300000000 implements MigrationInterface {
  name = 'CommunityInvitations1731300000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "community_invitations" (
        "id" uuid PRIMARY KEY DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "community_id" uuid NOT NULL REFERENCES "communities"("id") ON DELETE CASCADE,
        "created_by_id" uuid NOT NULL REFERENCES "users"("id") ON DELETE CASCADE,
        "token_hash" varchar(128) NOT NULL UNIQUE,
        "expires_at" TIMESTAMPTZ NOT NULL
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_community_invitations_community" ON "community_invitations" ("community_id")`,
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE IF EXISTS "community_invitations"`);
  }
}
