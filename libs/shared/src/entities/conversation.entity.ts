import { Column, Entity, Index } from "typeorm";
import { BaseEntity } from "./base.entity";

@Entity("conversations")
@Index(["user1Id", "user2Id"], { unique: true })
export class Conversation extends BaseEntity {
  @Column({ name: "user1_id", type: "uuid" })
  user1Id!: string;

  @Column({ name: "user2_id", type: "uuid" })
  user2Id!: string;

  @Column({ name: "last_message_at", type: "timestamptz", nullable: true })
  lastMessageAt!: Date | null;
}

@Entity("dm_messages")
@Index(["conversationId", "createdAt"])
export class DmMessage extends BaseEntity {
  @Column({ name: "conversation_id", type: "uuid" })
  conversationId!: string;

  @Column({ name: "sender_id", type: "uuid" })
  senderId!: string;

  @Column({ name: "ciphertext", type: "text" })
  ciphertext!: string;

  @Column({ name: "image_url", type: "varchar", length: 2048, nullable: true })
  imageUrl!: string | null;

  @Column({ name: "read_at", type: "timestamptz", nullable: true })
  readAt!: Date | null;
}

