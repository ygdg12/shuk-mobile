import { MigrationInterface, QueryRunner } from 'typeorm';

export class PollsAndInteractions1730200000000 implements MigrationInterface {
  name = 'PollsAndInteractions1730200000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE "polls" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "post_id" uuid NOT NULL,
        "ends_at" TIMESTAMPTZ NOT NULL,
        CONSTRAINT "PK_polls" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_polls_post" UNIQUE ("post_id"),
        CONSTRAINT "FK_polls_post" FOREIGN KEY ("post_id") REFERENCES "posts"("id") ON DELETE CASCADE
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "poll_options" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "poll_id" uuid NOT NULL,
        "text" varchar(200) NOT NULL,
        "vote_count" int NOT NULL DEFAULT 0,
        "sort_order" int NOT NULL DEFAULT 0,
        CONSTRAINT "PK_poll_options" PRIMARY KEY ("id"),
        CONSTRAINT "FK_poll_options_poll" FOREIGN KEY ("poll_id") REFERENCES "polls"("id") ON DELETE CASCADE
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "poll_votes" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "poll_id" uuid NOT NULL,
        "poll_option_id" uuid NOT NULL,
        "user_id" uuid NOT NULL,
        CONSTRAINT "PK_poll_votes" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_poll_vote_user" UNIQUE ("user_id", "poll_id"),
        CONSTRAINT "FK_poll_votes_poll" FOREIGN KEY ("poll_id") REFERENCES "polls"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_poll_votes_option" FOREIGN KEY ("poll_option_id") REFERENCES "poll_options"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_poll_votes_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "saved_posts" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL,
        "post_id" uuid NOT NULL,
        CONSTRAINT "PK_saved_posts" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_saved_post" UNIQUE ("user_id", "post_id"),
        CONSTRAINT "FK_saved_posts_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_saved_posts_post" FOREIGN KEY ("post_id") REFERENCES "posts"("id") ON DELETE CASCADE
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "hidden_posts" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "user_id" uuid NOT NULL,
        "post_id" uuid NOT NULL,
        CONSTRAINT "PK_hidden_posts" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_hidden_post" UNIQUE ("user_id", "post_id"),
        CONSTRAINT "FK_hidden_posts_user" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_hidden_posts_post" FOREIGN KEY ("post_id") REFERENCES "posts"("id") ON DELETE CASCADE
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "follows" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "follower_id" uuid NOT NULL,
        "following_id" uuid NOT NULL,
        CONSTRAINT "PK_follows" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_follow" UNIQUE ("follower_id", "following_id"),
        CONSTRAINT "FK_follows_follower" FOREIGN KEY ("follower_id") REFERENCES "users"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_follows_following" FOREIGN KEY ("following_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);
    await queryRunner.query(`
      CREATE TABLE "blocks" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
        "blocker_id" uuid NOT NULL,
        "blocked_id" uuid NOT NULL,
        CONSTRAINT "PK_blocks" PRIMARY KEY ("id"),
        CONSTRAINT "UQ_block" UNIQUE ("blocker_id", "blocked_id"),
        CONSTRAINT "FK_blocks_blocker" FOREIGN KEY ("blocker_id") REFERENCES "users"("id") ON DELETE CASCADE,
        CONSTRAINT "FK_blocks_blocked" FOREIGN KEY ("blocked_id") REFERENCES "users"("id") ON DELETE CASCADE
      )
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`DROP TABLE IF EXISTS "blocks"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "follows"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "hidden_posts"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "saved_posts"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "poll_votes"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "poll_options"`);
    await queryRunner.query(`DROP TABLE IF EXISTS "polls"`);
  }
}
