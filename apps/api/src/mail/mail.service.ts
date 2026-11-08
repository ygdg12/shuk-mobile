import { Injectable, Logger } from '@nestjs/common';
import * as nodemailer from 'nodemailer';
import type Transporter from 'nodemailer/lib/mailer';

type Recipient = { to: string; subject: string; text: string };

/**
 * Sends the account emails (OTP, password reset).
 *
 * Prefers the Brevo REST API (`https://api.brevo.com/v3/smtp/email`) when a
 * `BREVO_API_KEY` is present — useful from networks where the SMTP relay ports
 * (587/465) are unreachable — and otherwise falls back to SMTP through
 * nodemailer (MailHog locally, or any provider's relay).
 */
@Injectable()
export class MailService {
  private readonly logger = new Logger(MailService.name);
  private readonly brevoKey = process.env.BREVO_API_KEY?.trim();
  private readonly brevoEndpoint =
    process.env.BREVO_API_URL ?? 'https://api.brevo.com/v3/smtp/email';
  private transporter: Transporter | null = null;

  constructor() {
    if (!this.brevoKey && (process.env.SMTP_HOST ?? '').trim()) {
      this.transporter = nodemailer.createTransport({
        host: process.env.SMTP_HOST ?? 'localhost',
        port: Number(process.env.SMTP_PORT ?? 1025),
        secure: process.env.SMTP_SECURE === 'true',
        auth:
          process.env.SMTP_USER && process.env.SMTP_PASS
            ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS }
            : undefined,
      });
    }
  }

  async sendVerificationOtp(email: string, otp: string): Promise<void> {
    await this.send({
      to: email,
      subject: 'Verify your Shuk account',
      text: `Your verification code is: ${otp}. It expires in 15 minutes.`,
    });
    this.logger.log(`Verification email sent to ${email}`);
  }

  async sendPasswordReset(email: string, token: string): Promise<void> {
    const base = process.env.API_URL ?? 'http://localhost:3000';
    await this.send({
      to: email,
      subject: 'Reset your Shuk password',
      text: `Use this link to reset your password (expires in 1 hour): ${base}/reset?token=${token}`,
    });
    this.logger.log(`Password reset email sent to ${email}`);
  }

  private async send(msg: Recipient): Promise<void> {
    if (this.brevoKey) {
      await this.sendViaBrevoApi(msg);
      return;
    }
    if (!this.transporter) {
      throw new Error('No mail transport configured');
    }
    const from = process.env.MAIL_FROM ?? 'noreply@shuk.local';
    await this.transporter.sendMail({ from, ...msg });
  }

  /** Brevo v3 transactional email endpoint (works on port 443). */
  private async sendViaBrevoApi(msg: Recipient): Promise<void> {
    const key = this.brevoKey;
    if (!key) throw new Error('BREVO_API_KEY not set');
    const { name = 'Shuk', email } = this.parseSender(
      process.env.MAIL_FROM ?? 'Shuk <noreply@shuk.local>',
    );
    const res = await fetch(this.brevoEndpoint, {
      method: 'POST',
      headers: {
        'api-key': key,
        'content-type': 'application/json',
        accept: 'application/json',
      },
      body: JSON.stringify({
        sender: { name, email },
        to: [{ email: msg.to }],
        subject: msg.subject,
        textContent: msg.text,
      }),
    });
    if (!res.ok) {
      const detail = await res.text().catch(() => '');
      throw new Error(`Brevo API ${res.status}: ${detail}`);
    }
  }

  private parseSender(from: string): { name: string; email: string } {
    const match = /^\s*(.*?)\s*<([^>]+)>\s*$/.exec(from);
    if (match) {
      return { name: match[1] || 'Shuk', email: match[2] };
    }
    return { name: 'Shuk', email: from.trim() };
  }
}