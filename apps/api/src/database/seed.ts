import { config } from 'dotenv';
import { resolve } from 'path';
import { DataSource } from 'typeorm';

config({ path: resolve(__dirname, '../../../../.env') });
import * as argon2 from 'argon2';
import {
  ALL_ENTITIES,
  Ad,
  AdminRole,
  AdminUser,
  Community,
  CommunityMember,
  CommunityMemberRole,
  CommunityVisibility,
  Post,
  PostStatus,
  PostType,
  User,
  UserProfile,
  UserStatus,
  LoKeyPackage,
} from '@shuk/shared';

async function seed() {
  const ds = new DataSource({
    type: 'postgres',
    host: process.env.POSTGRES_HOST ?? 'localhost',
    port: Number(process.env.POSTGRES_PORT ?? 5432),
    username: process.env.POSTGRES_USER ?? 'shuk',
    password: process.env.POSTGRES_PASSWORD ?? 'shuk_dev_password',
    database: process.env.POSTGRES_DB ?? 'shuk',
    entities: ALL_ENTITIES,
  });
  await ds.initialize();

  const adminEmail = process.env.SEED_ADMIN_EMAIL ?? 'admin@shuk.local';
  const adminPass = process.env.SEED_ADMIN_PASSWORD ?? 'Admin123!change';
  const adminRepo = ds.getRepository(AdminUser);
  if (!(await adminRepo.findOne({ where: { email: adminEmail } }))) {
    await adminRepo.save(
      adminRepo.create({
        email: adminEmail,
        passwordHash: await argon2.hash(adminPass, { type: argon2.argon2id }),
        role: AdminRole.SUPER_ADMIN,
        totpEnabled: false,
      }),
    );
    console.log(`Seeded admin: ${adminEmail}`);
  }

  const userRepo = ds.getRepository(User);
  const profileRepo = ds.getRepository(UserProfile);
  let demoUser = await userRepo.findOne({ where: { username: 'demo_user' } });
  if (!demoUser) {
    demoUser = await userRepo.save(
      userRepo.create({
        email: 'demo@shuk.local',
        username: 'demo_user',
        passwordHash: await argon2.hash('Demo1234!', { type: argon2.argon2id }),
        status: UserStatus.ACTIVE,
        emailVerifiedAt: new Date(),
      }),
    );
    await profileRepo.save(profileRepo.create({ userId: demoUser.id }));
    console.log('Seeded demo user: demo@shuk.local / Demo1234!');
  }

  const communityRepo = ds.getRepository(Community);
  const memberRepo = ds.getRepository(CommunityMember);
  const postRepo = ds.getRepository(Post);

  let techCommunity = await communityRepo.findOne({ where: { slug: 'tech-talk' } });
  if (!techCommunity && demoUser) {
    techCommunity = await communityRepo.save(
      communityRepo.create({
        name: 'Tech Talk',
        slug: 'tech-talk',
        description: 'Discuss gadgets, software, and tech news.',
        visibility: CommunityVisibility.PUBLIC,
        allowedPostTypes: Object.values(PostType),
        createdById: demoUser.id,
      }),
    );
    await memberRepo.save(
      memberRepo.create({
        communityId: techCommunity.id,
        userId: demoUser.id,
        role: CommunityMemberRole.LEAD,
      }),
    );

    await postRepo.save([
      postRepo.create({
        communityId: techCommunity.id,
        authorId: demoUser.id,
        type: PostType.TEXT,
        status: PostStatus.PUBLISHED,
        title: 'Welcome to Tech Talk',
        body: 'Introduce yourself and share what you are building.',
        commentCount: 3,
      }),
    ]);
    console.log('Seeded community: tech-talk with sample posts');
  }

  const pkgRepo = ds.getRepository(LoKeyPackage);
  if ((await pkgRepo.count()) === 0) {
    await pkgRepo.save(
      pkgRepo.create({
        name: 'Single lo_key',
        priceCents: 499,
        quantity: 1,
        active: true,
      }),
    );
    console.log('Seeded lo_key package');
  }

  const adRepo = ds.getRepository(Ad);
  if ((await adRepo.count()) === 0) {
    await adRepo.save([
      adRepo.create({
        title: 'Welcome to Shuk',
        subtitle: 'Discover communities and join the conversation.',
        linkUrl: null,
        durationSeconds: 4,
        sortOrder: 0,
        active: true,
      }),
      adRepo.create({
        title: 'Find your people',
        subtitle: 'Your feed fills up as you join communities.',
        linkUrl: null,
        durationSeconds: 4,
        sortOrder: 1,
        active: true,
      }),
    ]);
    console.log('Seeded default ads');
  }

  await ds.destroy();
}

seed().catch((e) => {
  console.error(e);
  process.exit(1);
});
