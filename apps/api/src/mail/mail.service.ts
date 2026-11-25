import { Injectable, Logger } from '@nestjs/common';
import * as nodemailer from 'nodemailer';
import type Transporter from 'nodemailer/lib/mailer';

type Recipient = { to: string; subject: string; text: string };
type Sender = { name: string; email: string };

/** A hung provider must not hang a signup request forever. */
const MAIL_TIMEOUT_MS = 10_000;

/**
 * Sends the account emails (OTP, password reset).
 *
 * Brevo is supported in both shapes it ships:
 *  - REST API (`BREVO_API_KEY`), which only needs port 443;
 *  - SMTP relay (`SMTP_HOST=smtp-relay.brevo.com` + user/pass), used when no
 *    API key is set.
 *
 * Anything else (a missing key, an unverified sender, a rejected relay login)
 * throws. Callers are responsible for telling the user that delivery failed —
 * silently swallowing it leaves a pending account nobody can verify.
 */
@Injectable()
export class MailService {
  private readonly logger = new Logger(MailService.name);
  private readonly brevoKey = process.env.BREVO_API_KEY?.trim();
  private readonly brevoEndpoint =
    process.env.BREVO_API_URL?.trim() ||
    'https://api.brevo.com/v3/smtp/email';
  private readonly sender = this.resolveSender();
  private transporter: Transporter | null = null;

  constructor() {
    if (!this.brevoKey && (process.env.SMTP_HOST ?? '').trim()) {
      this.transporter = nodemailer.createTransport({
        host: process.env.SMTP_HOST!.trim(),
        port: Number(process.env.SMTP_PORT ?? 1025),
        secure: process.env.SMTP_SECURE === 'true',
        connectionTimeout: MAIL_TIMEOUT_MS,
        greetingTimeout: MAIL_TIMEOUT_MS,
        socketTimeout: MAIL_TIMEOUT_MS,
        auth:
          process.env.SMTP_USER && process.env.SMTP_PASS
            ? {
                user: process.env.SMTP_USER.trim(),
                pass: process.env.SMTP_PASS.trim(),
              }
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
    this.assertSender();
    if (this.brevoKey) {
      await this.sendViaBrevoApi(msg);
      return;
    }
    if (!this.transporter) {
      throw new Error(
        'No mail transport configured. Set BREVO_API_KEY or SMTP_HOST.',
      );
    }
    await this.transporter.sendMail({
      from: { name: this.sender.name, address: this.sender.email },
      to: msg.to,
      subject: msg.subject,
      text: msg.text,
      html: this.asHtml(msg.text),
    });
  }

  /** Brevo v3 transactional email endpoint (works on port 443). */
  private async sendViaBrevoApi(msg: Recipient): Promise<void> {
    const key = this.brevoKey;
    if (!key) throw new Error('BREVO_API_KEY not set');

    let res: Response;
    try {
      res = await fetch(this.brevoEndpoint, {
        method: 'POST',
        headers: {
          'api-key': key,
          'content-type': 'application/json',
          accept: 'application/json',
        },
        body: JSON.stringify({
          sender: this.sender,
          to: [{ email: msg.to }],
          subject: msg.subject,
          textContent: msg.text,
          htmlContent: this.asHtml(msg.text),
        }),
        signal: AbortSignal.timeout(MAIL_TIMEOUT_MS),
      });
    } catch (err) {
      throw new Error(
        `Brevo API request failed: ${err instanceof Error ? err.message : String(err)}`,
      );
    }

    if (!res.ok) {
      const detail = (await res.text().catch(() => '')).slice(0, 500);
      throw new Error(`Brevo API ${res.status}: ${detail}`);
    }
  }

  private resolveSender(): Sender {
    const raw =
      process.env.BREVO_SENDER_EMAIL?.trim() ||
      process.env.MAIL_FROM?.trim() ||
      '';
    if (!raw) return { name: 'Shuk', email: '' };

    const match = /^\s*(?:"([^"]*)"|(.*?))\s*<([^>]+)>\s*$/.exec(raw);
    if (match) {
      return {
        name: (match[1] ?? match[2] ?? '').trim() || 'Shuk',
        email: match[3]!.trim(),
      };
    }
    return {
      name: process.env.BREVO_SENDER_NAME?.trim() || 'Shuk',
      email: raw.replace(/^["']|["']$/g, '').trim(),
    };
  }

  private assertSender(): void {
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(this.sender.email)) {
      throw new Error(
        'MAIL_FROM (or BREVO_SENDER_EMAIL) must be a valid email address',
      );
    }
    if (this.brevoKey && this.sender.email.toLowerCase().endsWith('.local')) {
      throw new Error(
        'Brevo requires a verified sender address; set BREVO_SENDER_EMAIL to one verified in your Brevo account',
      );
    }
  }

  private asHtml(text: string): string {
    const escaped = text
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;');
    return `<div style="font-family:Arial,sans-serif;font-size:16px;line-height:1.6;color:#24212b">${escaped
      .split('\n')
      .map((line) => `<p style="margin:0 0 8px">${line}</p>`)
      .join('')}</div>`;
  }
}
