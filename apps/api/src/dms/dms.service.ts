import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Block, Conversation, DmMessage, User } from '@shuk/shared';
import {
  DataSource,
  FindOptionsWhere,
  IsNull,
  LessThan,
  Not,
  Repository,
} from 'typeorm';
import { decryptText, encryptText } from '../common/crypto/message-crypto.util';
import { NotificationsService } from '../notifications/notifications.service';
import { NotificationType } from '@shuk/shared';

@Injectable()
export class DmsService {
  constructor(
    @InjectRepository(Conversation)
    private conversations: Repository<Conversation>,
    @InjectRepository(DmMessage)
    private messages: Repository<DmMessage>,
    @InjectRepository(User) private users: Repository<User>,
    @InjectRepository(Block) private blocks: Repository<Block>,
    private notifications: NotificationsService,
    private dataSource: DataSource,
  ) {}

  async findOrCreateConversation(userId: string, otherUsername: string) {
    const other = await this.users
      .createQueryBuilder('u')
      .where('LOWER(u.username) = LOWER(:name)', { name: otherUsername })
      .getOne();
    if (!other) throw new NotFoundException('User not found');
    if (other.id === userId) {
      throw new BadRequestException('Cannot start a conversation with yourself');
    }
    await this.assertNotBlocked(userId, other.id);

    const [u1, u2] = [userId, other.id].sort();
    let convo = await this.conversations.findOne({ where: { user1Id: u1, user2Id: u2 } });
    if (!convo) {
      convo = await this.conversations.save(
        this.conversations.create({ user1Id: u1, user2Id: u2, lastMessageAt: null }),
      );
    }
    return this.shape(userId, convo);
  }

  async listConversations(userId: string) {
    const rows = await this.conversations
      .createQueryBuilder('c')
      .where('c.user1_id = :userId OR c.user2_id = :userId', { userId })
      .orderBy('c.last_message_at', 'DESC', 'NULLS LAST')
      .addOrderBy('c.created_at', 'DESC')
      .getMany();

    const shaped = await Promise.all(rows.map(async (c) => {
      const conversation = await this.shape(userId, c);
      return {
        ...conversation,
        unreadCount: await this.messages.count({
          where: {
            conversationId: c.id,
            senderId: Not(userId),
            readAt: IsNull(),
          },
        }),
      };
    }));
    return shaped.sort((a, b) => {
      const at = a.lastMessageAt ? new Date(a.lastMessageAt).getTime() : 0;
      const bt = b.lastMessageAt ? new Date(b.lastMessageAt).getTime() : 0;
      return bt - at;
    });
  }

  async listMessages(
    userId: string,
    conversationId: string,
    take = 50,
    before?: string,
  ) {
    await this.assertParticipant(userId, conversationId);
    // Newest window first, then reversed for display — an ASC read would
    // return the oldest `take` rows and never the tail of the conversation.
    const where: FindOptionsWhere<DmMessage> = { conversationId };
    const cursor = before ? new Date(before) : null;
    if (cursor && !Number.isNaN(cursor.getTime())) {
      where.createdAt = LessThan(cursor);
    }
    const rows = await this.messages.find({
      where,
      order: { createdAt: 'DESC' },
      take,
    });
    rows.reverse();
    return rows.map((m) => ({
      id: m.id,
      conversationId: m.conversationId,
      senderId: m.senderId,
      body: decryptText(m.ciphertext),
      imageUrl: m.imageUrl ?? null,
      readAt: m.readAt,
      createdAt: m.createdAt,
    }));
  }

  async sendMessage(
    userId: string,
    conversationId: string,
    text: string,
    imageUrl?: string | null,
  ) {
    await this.assertParticipant(userId, conversationId);
    const convo = await this.conversations.findOne({ where: { id: conversationId } });
    if (!convo) throw new NotFoundException('Conversation not found');

    const cleanImageUrl = imageUrl?.trim() || null;

    const msg = await this.dataSource.transaction(async (manager) => {
      const saved = await manager.save(
        manager.create(DmMessage, {
          conversationId,
          senderId: userId,
          ciphertext: encryptText(text),
          imageUrl: cleanImageUrl,
          readAt: null,
        }),
      );
      convo.lastMessageAt = saved.createdAt;
      await manager.save(Conversation, convo);
      return saved;
    });

    const recipientId = convo.user1Id === userId ? convo.user2Id : convo.user1Id;
    const sender = await this.users.findOne({ where: { id: userId } });
    const shaped = {
      id: msg.id,
      conversationId,
      senderId: userId,
      body: text,
      imageUrl: msg.imageUrl ?? null,
      readAt: null,
      createdAt: msg.createdAt,
    };
    void this.notifications.create(recipientId, NotificationType.DM_MESSAGE, {
      conversationId,
      fromUserId: userId,
      messageId: msg.id,
      actorUsername: sender?.username ?? null,
      snippet: text
        ? text.slice(0, 80)
        : msg.imageUrl
          ? 'Sent an image'
          : undefined,
    });
    return shaped;
  }

  async markRead(userId: string, conversationId: string) {
    await this.assertParticipant(userId, conversationId);
    await this.messages
      .createQueryBuilder()
      .update(DmMessage)
      .set({ readAt: new Date() })
      .where('conversation_id = :conversationId AND sender_id != :userId AND read_at IS NULL', {
        conversationId,
        userId,
      })
      .execute();
    void this.notifications.markReadByPayload?.(
      userId,
      NotificationType.DM_MESSAGE,
      'conversationId',
      conversationId,
    );
    return { read: true };
  }

  private async shape(userId: string, convo: Conversation) {
    const otherId = convo.user1Id === userId ? convo.user2Id : convo.user1Id;
    const other = await this.users.findOne({
      where: { id: otherId },
      relations: { profile: true },
    });
    return {
      id: convo.id,
      type: 'dm' as const,
      peer: {
        id: otherId,
        username: other?.username ?? null,
        avatarUrl: other?.profile?.avatarUrl ?? null,
      },
      lastMessageAt: convo.lastMessageAt,
      createdAt: convo.createdAt,
    };
  }

  async participantIds(conversationId: string): Promise<string[]> {
    const convo = await this.conversations.findOne({ where: { id: conversationId } });
    return convo ? [convo.user1Id, convo.user2Id] : [];
  }

  private async assertParticipant(userId: string, conversationId: string) {
    const convo = await this.conversations.findOne({ where: { id: conversationId } });
    if (!convo) throw new NotFoundException('Conversation not found');
    if (convo.user1Id !== userId && convo.user2Id !== userId) {
      throw new ForbiddenException('Not a conversation participant');
    }
    await this.assertNotBlocked(userId, convo.user1Id === userId ? convo.user2Id : convo.user1Id);
  }

  private async assertNotBlocked(userId: string, otherId: string) {
    const block = await this.blocks.findOne({
      where: [
        { blockerId: userId, blockedId: otherId },
        { blockerId: otherId, blockedId: userId },
      ],
    });
    if (block) throw new ForbiddenException('Messaging is not available with this user');
  }
}