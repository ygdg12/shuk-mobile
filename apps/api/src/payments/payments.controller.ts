import { Body, Controller, Get, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsUUID } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { PaymentsService } from './payments.service';

class CreateOrderDto {
  @IsUUID()
  packageId!: string;
}

@ApiTags('payments')
@Controller('payments')
export class PaymentsController {
  constructor(private payments: PaymentsService) {}

  @Get('packages')
  listPackages() {
    return this.payments.listPackages();
  }

  @Post('orders')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  createOrder(@CurrentUser() user: { sub: string }, @Body() dto: CreateOrderDto) {
    return this.payments.createOrder(user.sub, dto.packageId);
  }

  @Get('keys')
  @ApiBearerAuth()
  @UseGuards(JwtAuthGuard)
  myKeys(@CurrentUser() user: { sub: string }) {
    return this.payments.listKeys(user.sub);
  }

  @Post('mock/webhook')
  mockWebhook(@Body() body: { providerRef: string }) {
    return this.payments.completeMockPayment(body.providerRef);
  }

  @Get('mock/checkout')
  mockCheckout(@Query('ref') ref: string) {
    return this.payments.completeMockPayment(ref);
  }
}
