import { MigrationInterface, QueryRunner } from 'typeorm';

export class InitialSchema1730000000000 implements MigrationInterface {
  name = 'InitialSchema1730000000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS "uuid-ossp"`);
    await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS "pg_trgm"`);

    await queryRunner.query(`
      CREATE TYPE "users_status_enum" AS ENUM(
        'pending_verification', 'pending_username', 'active', 'suspended', 'banned'
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "users" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "email" varchar(255) NOT NULL,
        "username" varchar(20),
        "password_hash" varchar(255) NOT NULL,
        "status" "users_status_enum" NOT NULL DEFAULT 'pending_verification',
        "email_verified_at" TIMESTAMPTZ,
        "suspended_until" TIMESTAMPTZ,
        CONSTRAINT "PK_users" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_users_email" UNIQUE ("email")
      )
    `);
    await queryRunner.query(
      `CREATE UNIQUE INDEX "users_username_lower_idx" ON "users" (LOWER("username")) WHERE "username" IS NOT NULL`,
    );

    await queryRunner.query(`
      CREATE TABLE "user_profiles" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL,
        "bio" text,
        "avatar_url" varchar(512),
        "karma_score" int NOT NULL DEFAULT 0,
        CONSTRAINT "PK_user_profiles" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_user_profiles_user" UNIQUE ("user_id"),
        CONSTRAINT "FK_user_profiles_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      CREATE TABLE "refresh_tokens" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL,
        "token_hash" varchar(128) NOT NULL,
        "family_id" uuid NOT NULL,
        "expires_at" TIMESTAMPTZ NOT NULL,
        "revoked_at" TIMESTAMPTZ,
        "device_info" jsonb,
        "replaced_by_id" uuid,
        CONSTRAINT "PK_refresh_tokens" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_refresh_token_hash" UNIQUE ("token_hash"),
        CONSTRAINT "FK_refresh_tokens_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);
    await queryRunner.query(`CREATE INDEX "IDX_refresh_family" ON "refresh_tokens" ("family_id")`);

    await queryRunner.query(`
      CREATE TABLE "email_verifications" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL,
        "otp_hash" varchar(128),
        "token_hash" varchar(128),
        "expires_at" TIMESTAMPTZ NOT NULL,
        "consumed_at" TIMESTAMPTZ,
        CONSTRAINT "PK_email_verifications" PRIMARY KEY ("id"),
        CONSTRAINT "FK_email_verifications_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      CREATE TABLE "password_resets" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL,
        "token_hash" varchar(128) NOT NULL,
        "expires_at" TIMESTAMPTZ NOT NULL,
        "consumed_at" TIMESTAMPTZ,
        CONSTRAINT "PK_password_resets" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_password_reset_token" UNIQUE ("token_hash"),
        CONSTRAINT "FK_password_resets_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);

    await queryRunner.query(`
      CREATE TYPE "community_visibility_enum" AS ENUM('public', 'restricted', 'private')
    `);
    await queryRunner.query(`
      CREATE TABLE "communities" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "name" varchar(80) NOT NULL,
        "slug" varchar(80) NOT NULL,
        "description" text,
        "icon_url" varchar(512),
        "banner_url" varchar(512),
        "visibility" "community_visibility_enum" NOT NULL DEFAULT 'public',
        "nsfw" boolean NOT NULL DEFAULT false,
        "post_approval_required" boolean NOT NULL DEFAULT false,
        "allowed_post_types" jsonb NOT NULL DEFAULT '[]',
        "created_by_id" uuid NOT NULL,
        "search_vector" tsvector,
        CONSTRAINT "PK_communities" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_communities_slug" UNIQUE ("slug")
      )
    `);
    await queryRunner.query(
      `CREATE UNIQUE INDEX "communities_name_lower_idx" ON "communities" (LOWER("name"))`,
    );
    await queryRunner.query(
      `CREATE INDEX "communities_search_gin" ON "communities" USING GIN ("search_vector")`,
    );
    await queryRunner.query(
      `CREATE INDEX "communities_name_trgm" ON "communities" USING GIN ("name" gin_trgm_ops)`,
    );

    await queryRunner.query(`
      CREATE TYPE "post_type_enum" AS ENUM('text', 'image', 'video', 'link', 'poll')
    `);
    await queryRunner.query(`
      CREATE TYPE "post_status_enum" AS ENUM('published', 'pending_approval', 'removed')
    `);
    await queryRunner.query(`
      CREATE TABLE "posts" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "community_id" uuid NOT NULL,
        "author_id" uuid NOT NULL,
        "type" "post_type_enum" NOT NULL,
        "status" "post_status_enum" NOT NULL DEFAULT 'published',
        "title" varchar(300) NOT NULL,
        "body" text,
        "link_url" varchar(2048),
        "vote_score" int NOT NULL DEFAULT 0,
        "comment_count" int NOT NULL DEFAULT 0,
        "removed_at" TIMESTAMPTZ,
        "search_vector" tsvector,
        CONSTRAINT "PK_posts" PRIMARY KEY ("id")
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_posts_community_created" ON "posts" ("community_id", "created_at")`,
    );
    await queryRunner.query(
      `CREATE INDEX "IDX_posts_ranking" ON "posts" ("comment_count" DESC, "created_at" DESC)`,
    );
    await queryRunner.query(
      `CREATE INDEX "posts_search_gin" ON "posts" USING GIN ("search_vector")`,
    );

    await queryRunner.query(`
      CREATE TABLE "comments" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "post_id" uuid NOT NULL,
        "author_id" uuid NOT NULL,
        "parent_id" uuid,
        "path" varchar(2048) NOT NULL,
        "depth" int NOT NULL DEFAULT 0,
        "body" text NOT NULL,
        "vote_score" int NOT NULL DEFAULT 0,
        "edited_at" TIMESTAMPTZ,
        "deleted_at" TIMESTAMPTZ,
        "search_vector" tsvector,
        CONSTRAINT "PK_comments" PRIMARY KEY ("id")
      )
    `);
    await queryRunner.query(
      `CREATE INDEX "IDX_comments_post_path" ON "comments" ("post_id", "path")`,
    );
    await queryRunner.query(
      `CREATE INDEX "comments_search_gin" ON "comments" USING GIN ("search_vector")`,
    );

    await queryRunner.query(`
      CREATE TABLE "votes" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL,
        "target_type" varchar(16) NOT NULL,
        "target_id" uuid NOT NULL,
        "value" smallint NOT NULL,
        CONSTRAINT "PK_votes" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_vote_user_target" UNIQUE ("user_id", "target_type", "target_id")
      )
    `);

    await queryRunner.query(`
      CREATE TYPE "admin_role_enum" AS ENUM('super_admin', 'moderator_admin', 'support')
    `);
    await queryRunner.query(`
      CREATE TABLE "admin_users" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "email" varchar(255) NOT NULL,
        "password_hash" varchar(255) NOT NULL,
        "role" "admin_role_enum" NOT NULL,
        "totp_secret" varchar(128),
        "totp_enabled" boolean NOT NULL DEFAULT false,
        "last_login_at" TIMESTAMPTZ,
        CONSTRAINT "PK_admin_users" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_admin_email" UNIQUE ("email")
      )
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE IF EXISTS "admin_users"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "admin_role_enum"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "votes"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "comments"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "posts"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "post_status_enum"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "post_type_enum"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "communities"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "community_visibility_enum"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "password_resets"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "email_verifications"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "refresh_tokens"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "user_profiles"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "users"`);
    await queryRunner.query(`DROP TYPE IF EXISTS "users_status_enum"`);
  }
}
