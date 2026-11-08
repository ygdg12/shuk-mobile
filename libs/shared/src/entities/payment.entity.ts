import { Column, Entity, Index } from 'typeorm';
import { LoKeyStatus, PaymentStatus } from '../enums';
import { BaseEntity } from './base.entity';

@Entity('lo_key_packages')
export class LoKeyPackage extends BaseEntity {
  @Column({ type: 'varchar', length: 120 })
  name!: string;

  @Column({ name: 'price_cents', type: 'int' })
  priceCents!: number;

  @Column({ type: 'int', default: 1 })
  quantity!: number;

  @Column({ type: 'boolean', default: true })
  active!: boolean;
}

@Entity('payments')
@Index(['providerRef'], { unique: true })
export class Payment extends BaseEntity {
  @Column({ name: 'user_id', type: 'uuid' })
  userId!: string;

  @Column({ name: 'package_id', type: 'uuid' })
  packageId!: string;

  @Column({ name: 'amount_cents', type: 'int' })
  amountCents!: number;

  @Column({ type: 'enum', enum: PaymentStatus, default: PaymentStatus.PENDING })
  status!: PaymentStatus;

  @Column({ name: 'provider_ref', type: 'varchar', length: 128 })
  providerRef!: string;
}

@Entity('lo_keys')
@Index(['ownerId', 'status'])
export class LoKey extends BaseEntity {
  @Column({ name: 'owner_id', type: 'uuid' })
  ownerId!: string;

  @Column({ name: 'payment_id', type: 'uuid', nullable: true })
  paymentId!: string | null;

  @Column({ type: 'enum', enum: LoKeyStatus, default: LoKeyStatus.AVAILABLE })
  status!: LoKeyStatus;

  @Column({ name: 'consumed_at', type: 'timestamptz', nullable: true })
  consumedAt!: Date | null;

  @Column({ name: 'room_id', type: 'uuid', nullable: true })
  roomId!: string | null;
}
