import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { LoKey, LoKeyPackage, Payment } from '@shuk/shared';
import { AuthModule } from '../auth/auth.module';
import { MockPaymentProvider, PaymentProvider } from './payment.provider';
import { PaymentsController } from './payments.controller';
import { PaymentsService } from './payments.service';

@Module({
  imports: [TypeOrmModule.forFeature([LoKeyPackage, Payment, LoKey]), AuthModule],
  controllers: [PaymentsController],
  providers: [
    MockPaymentProvider,
    { provide: PaymentProvider, useExisting: MockPaymentProvider },
    PaymentsService,
  ],
  exports: [PaymentsService],
})
export class PaymentsModule {}
