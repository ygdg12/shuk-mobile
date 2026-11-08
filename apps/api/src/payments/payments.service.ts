import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { LoKey, LoKeyPackage, LoKeyStatus, Payment, PaymentStatus } from '@shuk/shared';
import { DataSource, Repository } from 'typeorm';
import { MockPaymentProvider } from './payment.provider';

@Injectable()
export class PaymentsService {
  constructor(
    @InjectRepository(LoKeyPackage) private packages: Repository<LoKeyPackage>,
    @InjectRepository(Payment) private payments: Repository<Payment>,
    @InjectRepository(LoKey) private loKeys: Repository<LoKey>,
    private provider: MockPaymentProvider,
    private dataSource: DataSource,
  ) {}

  listPackages() {
    return this.packages.find({ where: { active: true } });
  }

  async createOrder(userId: string, packageId: string) {
    const pkg = await this.packages.findOne({ where: { id: packageId, active: true } });
    if (!pkg) throw new NotFoundException('Package not found');
    const order = await this.provider.createOrder(userId, packageId, pkg.priceCents);
    await this.payments.save(
      this.payments.create({
        userId,
        packageId,
        amountCents: pkg.priceCents,
        status: PaymentStatus.PENDING,
        providerRef: order.providerRef,
      }),
    );
    return order;
  }

  async completeMockPayment(providerRef: string) {
    const payment = await this.payments.findOne({ where: { providerRef } });
    if (!payment || payment.status !== PaymentStatus.PENDING) {
      throw new BadRequestException('Invalid payment');
    }
    const pkg = await this.packages.findOne({ where: { id: payment.packageId } });
    if (!pkg) throw new NotFoundException('Package not found');

    return this.dataSource.transaction(async (manager) => {
      payment.status = PaymentStatus.COMPLETED;
      await manager.save(payment);
      const keys: LoKey[] = [];
      for (let i = 0; i < pkg.quantity; i++) {
        keys.push(
          manager.create(LoKey, {
            ownerId: payment.userId,
            paymentId: payment.id,
            status: LoKeyStatus.AVAILABLE,
          }),
        );
      }
      await manager.save(keys);
      return { paymentId: payment.id, keysIssued: keys.length };
    });
  }

  async listKeys(userId: string) {
    return this.loKeys.find({
      where: { ownerId: userId, status: LoKeyStatus.AVAILABLE },
    });
  }
}
