import { Injectable } from '@nestjs/common';
import { randomUUID } from 'crypto';

export interface CreateOrderResult {
  providerRef: string;
  checkoutUrl: string;
}

export abstract class PaymentProvider {
  abstract createOrder(
    userId: string,
    packageId: string,
    amountCents: number,
  ): Promise<CreateOrderResult>;
  abstract verifyWebhookSignature(payload: string, signature: string): boolean;
}

@Injectable()
export class MockPaymentProvider extends PaymentProvider {
  async createOrder(
    _userId: string,
    packageId: string,
    amountCents: number,
  ): Promise<CreateOrderResult> {
    const providerRef = `mock_${randomUUID()}`;
    const base = process.env.API_URL ?? 'http://localhost:3021';
    return {
      providerRef,
      checkoutUrl: `${base}/api/v1/payments/mock/checkout?ref=${providerRef}&packageId=${packageId}&amount=${amountCents}`,
    };
  }

  verifyWebhookSignature(_payload: string, _signature: string): boolean {
    return true;
  }
}
