import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  Community,
  CommunityBan,
  CommunityInvitation,
  CommunityMember,
  CommunityMemberRole,
  CommunityRule,
  CommunityVisibility,
  PostType,
  UserStatus,
  User,
} from '@shuk/shared';
import { randomBytes } from 'crypto';
import { In, Repository } from 'typeorm';
import { CursorPage, decodeCursor, encodeCursor } from '../common/pagination/cursor';
import { slugify } from '../common/utils/slug.util';
import { sha256 } from '../auth/crypto.util';
import {
  CreateCommunityDto,
  UpdateCommunityRulesDto,
  UpdateCommunitySettingsDto,
} from './dto/community.dto';

/** How long a community invite link stays usable. */
const INVITE_TTL_MS = 7 * 24 * 60 * 60 * 1000;

@Injectable()
export class CommunitiesService {
  constructor(
    @InjectRepository(Community) private communities: Repository<Community>,
    @InjectRepository(CommunityMember) private members: Repository<CommunityMember>,
    @InjectRepository(CommunityRule) private rules: Repository<CommunityRule>,
    @InjectRepository(CommunityBan) private bans: Repository<CommunityBan>,
    @InjectRepository(CommunityInvitation)
    private invitations: Repository<CommunityInvitation>,
    @InjectRepository(User) private users: Repository<User>,
  ) {}

  async create(userId: string, dto: CreateCommunityDto) {
    await this.assertActiveUser(userId);

    const nameTaken = await this.communities
      .createQueryBuilder('c')
      .where('LOWER(c.name) = LOWER(:name)', { name: dto.name })
      .getOne();
    if (nameTaken) throw new ConflictException('Community name taken');

    let slug = slugify(dto.name);
    if (!slug) slug = `c-${Date.now()}`;
    const slugTaken = await this.communities.findOne({ where: { slug } });
    if (slugTaken) slug = `${slug}-${Date.now().toString(36)}`;

    const community = await this.communities.save(
      this.communities.create({
        name: dto.name.trim(),
        slug,
        description: dto.description ?? null,
        visibility: dto.visibility ?? CommunityVisibility.PUBLIC,
        nsfw: dto.nsfw ?? false,
        allowedPostTypes: Object.values(PostType),
        createdById: userId,
      }),
    );

    await this.members.save(
      this.members.create({
        communityId: community.id,
        userId,
        role: CommunityMemberRole.LEAD,
      }),
    );

    if (dto.rules?.length) {
      await this.rules.save(
        dto.rules.map((rule, i) =>
          this.rules.create({
            communityId: community.id,
            title: rule.title,
            body: rule.body,
            sortOrder: i,
          }),
        ),
      );
    }

    return this.toCommunityDto(community, userId, true);
  }

  async findBySlug(slug: string, userId?: string) {
    const community = await this.communities.findOne({ where: { slug } });
    if (!community) throw new NotFoundException('Community not found');
    const member = userId
      ? await this.members.findOne({ where: { communityId: community.id, userId } })
      : null;
    // A private community is invisible to everyone who has not joined, so it
    // 404s rather than 403s - its very existence is not public knowledge.
    if (community.visibility === CommunityVisibility.PRIVATE && !member) {
      throw new NotFoundException('Community not found');
    }
    const rules = await this.rules.find({
      where: { communityId: community.id },
      order: { sortOrder: 'ASC' },
    });
    return {
      ...this.toCommunityDto(community, userId, !!member),
      isModerator:
        member?.role === CommunityMemberRole.MODERATOR ||
        member?.role === CommunityMemberRole.LEAD,
      rules: rules.map((r) => ({ id: r.id, title: r.title, body: r.body })),
    };
  }

  async list(
    cursor?: string,
    sort: 'new' | 'trending' = 'new',
    userId?: string,
  ): Promise<CursorPage<ReturnType<CommunitiesService['toCommunityDto']>>> {
    const decoded = decodeCursor(cursor);
    const qb = this.communities.createQueryBuilder('c');
    if (userId) {
      // Public communities plus the private ones this member belongs to, so a
      // private community is discoverable to those already inside it but to
      // nobody else.
      qb.leftJoin(
        CommunityMember,
        'm',
        'm.community_id = c.id AND m.user_id = :uid',
        { uid: userId },
      ).where('(c.visibility = :vis OR m.id IS NOT NULL)', {
        vis: CommunityVisibility.PUBLIC,
      });
    } else {
      qb.where('c.visibility = :vis', { vis: CommunityVisibility.PUBLIC });
    }

    if (decoded) {
      qb.andWhere(
        '(c.created_at < :createdAt OR (c.created_at = :createdAt AND c.id < :id))',
        { createdAt: decoded.createdAt, id: decoded.id },
      );
    }

    if (sort === 'new') {
      qb.orderBy('c.created_at', 'DESC').addOrderBy('c.id', 'DESC');
    } else {
      qb.orderBy('c.created_at', 'DESC');
    }

    const rows = await qb.take(21).getMany();
    const hasMore = rows.length > 20;
    const data = hasMore ? rows.slice(0, 20) : rows;
    const memberships =
      userId && data.length
        ? await this.members.find({
            where: { userId, communityId: In(data.map((c) => c.id)) },
          })
        : [];
    const memberSet = new Set(memberships.map((m) => m.communityId));

    return {
      data: data.map((c) => this.toCommunityDto(c, userId, memberSet.has(c.id))),
      nextCursor:
        hasMore && data.length
          ? encodeCursor(data[data.length - 1].createdAt, data[data.length - 1].id)
          : null,
    };
  }

  async join(userId: string, communityId: string) {
    await this.assertActiveUser(userId);
    const community = await this.communities.findOne({ where: { id: communityId } });
    if (!community) throw new NotFoundException('Community not found');
    if (community.visibility === CommunityVisibility.PRIVATE) {
      throw new ForbiddenException('Invite required for private communities');
    }
    if (await this.isBanned(userId, communityId)) {
      throw new ForbiddenException('You are banned from this community');
    }
    const existing = await this.members.findOne({ where: { communityId, userId } });
    if (existing) return { joined: true };
    await this.members.save(
      this.members.create({ communityId, userId, role: CommunityMemberRole.MEMBER }),
    );
    return { joined: true };
  }

  /**
   * Mints a shareable invite link for a community. Moderators only: it is the
   * credential that gets someone past a private community's door.
   */
  async createInvite(userId: string, communityId: string) {
    await this.assertModerator(userId, communityId);
    const rawToken = randomBytes(32).toString('base64url');
    await this.invitations.save(
      this.invitations.create({
        communityId,
        createdById: userId,
        tokenHash: sha256(rawToken),
        expiresAt: new Date(Date.now() + INVITE_TTL_MS),
      }),
    );
    // The token is handed to a client that replays it as
    // `POST /api/v1/communities/join?token=`, so this path must match the
    // mounted controller exactly.
    const base = process.env.API_URL ?? 'http://localhost:3021';
    return {
      token: rawToken,
      invitationLink: `${base}/api/v1/communities/join?token=${encodeURIComponent(rawToken)}`,
    };
  }

  /**
   * Redeems an invite token. Works for either visibility: a public community
   * needs no token, but joining by one is harmless; a private community can
   * only be entered this way.
   */
  async joinByToken(userId: string, token: string) {
    if (!token) throw new BadRequestException('Invitation token required');
    await this.assertActiveUser(userId);
    const invite = await this.invitations.findOne({
      where: { tokenHash: sha256(token) },
    });
    if (!invite || invite.expiresAt < new Date()) {
      throw new BadRequestException('Invalid or expired invitation');
    }
    const community = await this.communities.findOne({
      where: { id: invite.communityId },
    });
    if (!community) throw new NotFoundException('Community not found');
    if (await this.isBanned(userId, community.id)) {
      throw new ForbiddenException('You are banned from this community');
    }
    const existing = await this.members.findOne({
      where: { communityId: community.id, userId },
    });
    if (!existing) {
      await this.members.save(
        this.members.create({
          communityId: community.id,
          userId,
          role: CommunityMemberRole.MEMBER,
        }),
      );
    }
    return { joined: true, communityId: community.id, slug: community.slug };
  }

  async leave(userId: string, communityId: string) {
    const member = await this.members.findOne({ where: { communityId, userId } });
    if (!member) return { left: true };
    if (member.role === CommunityMemberRole.LEAD) {
      const modCount = await this.members.count({
        where: { communityId, role: CommunityMemberRole.MODERATOR },
      });
      if (modCount === 0) {
        throw new ForbiddenException('Assign another moderator before leaving as lead');
      }
    }
    await this.members.remove(member);
    return { left: true };
  }

  async updateRules(userId: string, communityId: string, dto: UpdateCommunityRulesDto) {
    await this.assertModerator(userId, communityId);
    await this.rules.delete({ communityId });
    await this.rules.save(
      dto.rules.map((rule, i) =>
        this.rules.create({
          communityId,
          title: rule.title,
          body: rule.body,
          sortOrder: i,
        }),
      ),
    );
    return { updated: true };
  }

  async updateSettings(
    userId: string,
    communityId: string,
    dto: UpdateCommunitySettingsDto,
  ) {
    await this.assertModerator(userId, communityId);
    const community = await this.communities.findOne({ where: { id: communityId } });
    if (!community) throw new NotFoundException('Community not found');
    if (dto.description !== undefined) community.description = dto.description;
    if (dto.postApprovalRequired !== undefined) {
      community.postApprovalRequired = dto.postApprovalRequired;
    }
    if (dto.allowedPostTypes !== undefined) {
      community.allowedPostTypes = dto.allowedPostTypes;
    }
    await this.communities.save(community);
    return this.toCommunityDto(community, userId, true);
  }

  async isBanned(userId: string, communityId: string): Promise<boolean> {
    const ban = await this.bans.findOne({ where: { communityId, userId } });
    if (!ban) return false;
    if (ban.expiresAt && ban.expiresAt < new Date()) {
      await this.bans.remove(ban);
      return false;
    }
    return true;
  }

  async assertCanPost(userId: string, communityId: string): Promise<Community> {
    await this.assertActiveUser(userId);
    const community = await this.communities.findOne({ where: { id: communityId } });
    if (!community) throw new NotFoundException('Community not found');
    if (await this.isBanned(userId, communityId)) {
      throw new ForbiddenException('You are banned from this community');
    }
    const member = await this.members.findOne({ where: { communityId, userId } });
    if (!member) throw new ForbiddenException('Join the community before posting');
    return community;
  }

  private async assertModerator(userId: string, communityId: string) {
    const member = await this.members.findOne({ where: { communityId, userId } });
    if (
      !member ||
      (member.role !== CommunityMemberRole.MODERATOR &&
        member.role !== CommunityMemberRole.LEAD)
    ) {
      throw new ForbiddenException('Moderator access required');
    }
  }

  private async assertActiveUser(userId: string) {
    const user = await this.users.findOne({ where: { id: userId } });
    if (!user || user.status !== UserStatus.ACTIVE) {
      throw new ForbiddenException('Active account required');
    }
  }

  private toCommunityDto(community: Community, userId?: string, isMember = false) {
    return {
      id: community.id,
      name: community.name,
      slug: community.slug,
      description: community.description,
      iconUrl: community.iconUrl,
      bannerUrl: community.bannerUrl,
      visibility: community.visibility,
      nsfw: community.nsfw,
      postApprovalRequired: community.postApprovalRequired,
      allowedPostTypes: community.allowedPostTypes,
      createdAt: community.createdAt,
      isMember: userId ? isMember : undefined,
    };
  }
}
