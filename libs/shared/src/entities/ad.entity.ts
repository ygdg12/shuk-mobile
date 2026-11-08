import { Column, Entity } from 'typeorm';
import { BaseEntity } from './base.entity';

@Entity('ads')
export class Ad extends BaseEntity {
  @Column({ type: 'varchar', length: 140 })
  title!: string;

  @Column({ type: 'text', nullable: true })
  subtitle!: string | null;

  @Column({ name: 'image_key', type: 'varchar', length: 512, nullable: true })
  imageKey!: string | null;

  @Column({ name: 'image_url', type: 'varchar', length: 1024, nullable: true })
  imageUrl!: string | null;

  @Column({ name: 'link_url', type: 'varchar', length: 1024, nullable: true })
  linkUrl!: string | null;

  @Column({ name: 'duration_seconds', type: 'int', default: 4 })
  durationSeconds!: number;

  @Column({ name: 'sort_order', type: 'int', default: 0 })
  sortOrder!: number;

  @Column({ type: 'boolean', default: true })
  active!: boolean;
}