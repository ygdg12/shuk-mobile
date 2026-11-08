import { MigrationInterface, QueryRunner } from 'typeorm';

export class CommunityMembership1730100000000 implements MigrationInterface {
  name = 'CommunityMembership1730100000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "community_rules" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "community_id" uuid NOT NULL,
        "title" varchar(200) NOT NULL,
        "body" text NOT NULL,
        "sort_order" int NOT NULL DEFAULT 0,
        CONSTRAINT "PK_community_rules" PRIMARY KEY ("id"),
        CONSTRAINT "FK_community_rules_community" FOREIGN KEY ("community_id") REFERENCES "communities"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      CREATE TABLE "community_members" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "community_id" uuid NOT NULL,
        "user_id" uuid NOT NULL,
        "role" varchar(20) NOT NULL DEFAULT 'member',
        CONSTRAINT "PK_community_members" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_community_member" UNIQUE ("community_id", "user_id"),
        CONSTRAINT "FK_community_members_community" FOREIGN KEY ("community_id") REFERENCES "communities"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_community_members_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      CREATE TABLE "community_bans" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "community_id" uuid NOT NULL,
        "user_id" uuid NOT NULL,
        "reason" text,
        "expires_at" TIMESTAMPTZ,
        "banned_by_id" uuid NOT NULL,
        CONSTRAINT "PK_community_bans" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_community_ban" UNIQUE ("community_id", "user_id"),
        CONSTRAINT "FK_community_bans_community" FOREIGN KEY ("community_id") REFERENCES "communities"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_community_bans_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      CREATE TABLE "post_media" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "post_id" uuid NOT NULL,
        "key" varchar(128) NOT NULL,
        "mime_type" varchar(128) NOT NULL,
        "sort_order" int NOT NULL DEFAULT 0,
        "status" varchar(32) NOT NULL DEFAULT 'quarantine',
        CONSTRAINT "PK_post_media" PRIMARY KEY ("id"),
        CONSTRAINT "FK_post_media_post" FOREIGN KEY ("post_id") REFERENCES "posts"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      ALTER TABLE "posts"
      ADD CONSTRAINT "FK_posts_community" FOREIGN KEY ("community_id") REFERENCES "communities"("id") ON DELETE CASCADE,
      ADD CONSTRAINT "FK_posts_author" FOREIGN KEY ("author_id") REFERENCES "users"("id") ON DELETE CASCADE
    `);

    await queryRunner.query(`
      ALTER TABLE "communities"
      ADD CONSTRAINT "FK_communities_creator" FOREIGN KEY ("created_by_id") REFERENCES "users"("id") ON DELETE RESTRICT
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`ALTER TABLE "communities" DROP CONSTRAINT IF EXISTS "FK_communities_creator"`);
    await queryRunner.query(`ALTER TABLE "posts" DROP CONSTRAINT IF EXISTS "FK_posts_author"`);
    await queryRunner.query(`ALTER TABLE "posts" DROP CONSTRAINT IF EXISTS "FK_posts_community"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "post_media"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "community_bans"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "community_members"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "community_rules"`);
  }
}
