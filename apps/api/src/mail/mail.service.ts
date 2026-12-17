import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import * as nodemailer from 'nodemailer';
import type Transporter from 'nodemailer/lib/mailer';

type Recipient = { to: string; subject: string; text: string };
type Sender = { name: string; email: string };
type SmtpEndpoint = { host: string; port: number; secure: boolean };

/** A hung provider must not hang a signup request forever. */
const MAIL_TIMEOUT_MS = 10_000;
const FALLBACK_PRIMARY_TIMEOUT_MS = 5_000;
const BREVO_SMTP_ALT_PORT = 2525;
const RENDER_BLOCKED_SMTP_PORTS = new Set([25, 465, 587]);
const SMTP_CONNECTION_ERROR_CODES = new Set([
  'ETIMEDOUT',
  'ECONNREFUSED',
  'ECONNRESET',
  'ESOCKET',
  'ENETUNREACH',
  'EHOSTUNREACH',
  'EAI_AGAIN',
]);

function cleanEnv(value: string | undefined): string {
  let current = (value ?? '').trim();
  while (
    current.length >= 2 &&
    ((current.startsWith('"') && current.endsWith('"')) ||
      (current.startsWith("'") && current.endsWith("'")))
  ) {
    current = current.slice(1, -1).trim();
  }
  return current;
}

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
export class MailService implements OnModuleInit {
  private readonly logger = new Logger(MailService.name);
  private readonly rawBrevoKey = cleanEnv(process.env.BREVO_API_KEY);
  private readonly hasSmtpKeyInBrevoVar =
    this.rawBrevoKey.startsWith('xsmtpsib-');
  private readonly brevoKey = this.hasSmtpKeyInBrevoVar ? '' : this.rawBrevoKey;
  private readonly brevoEndpoint =
    cleanEnv(process.env.BREVO_API_URL) ||
    'https://api.brevo.com/v3/smtp/email';
  private readonly sender = this.resolveSender();
  private readonly isRender =
    cleanEnv(process.env.RENDER).toLowerCase() === 'true' ||
    Boolean(cleanEnv(process.env.RENDER_SERVICE_ID));
  private transporter: Transporter | null = null;
  private fallbackTransporter: Transporter | null = null;
  private primaryEndpoint: SmtpEndpoint | null = null;
  private fallbackEndpoint: SmtpEndpoint | null = null;

  constructor() {
    const smtpHost = cleanEnv(process.env.SMTP_HOST);
    if (!this.brevoKey && smtpHost) {
      const configuredPortRaw = Number(cleanEnv(process.env.SMTP_PORT) || 1025);
      const configuredPort =
        Number.isFinite(configuredPortRaw) && configuredPortRaw > 0
          ? configuredPortRaw
          : 1025;
      const configuredSecure = cleanEnv(process.env.SMTP_SECURE) === 'true';
      const smtpUser = cleanEnv(process.env.SMTP_USER);
      const smtpPass =
        cleanEnv(process.env.SMTP_PASS) ||
        (this.hasSmtpKeyInBrevoVar ? this.rawBrevoKey : '');
      const isBrevoSmtp = /(?:^|\.)(?:brevo|sendinblue)\.com$/i.test(
        smtpHost,
      );

      // Render free tier blocks outbound TCP ports 25, 465, and 587; Brevo accepts STARTTLS on 2525.
      if (isBrevoSmtp && RENDER_BLOCKED_SMTP_PORTS.has(configuredPort)) {
        if (this.isRender) {
          this.primaryEndpoint = {
            host: smtpHost,
            port: BREVO_SMTP_ALT_PORT,
            secure: false,
          };
          this.transporter = this.buildTransporter(
            this.primaryEndpoint,
            smtpUser,
            smtpPass,
            MAIL_TIMEOUT_MS,
          );
        } else {
          this.primaryEndpoint = {
            host: smtpHost,
            port: configuredPort,
            secure: configuredSecure,
          };
          this.fallbackEndpoint = {
            host: smtpHost,
            port: BREVO_SMTP_ALT_PORT,
            secure: false,
          };
          this.transporter = this.buildTransporter(
            this.primaryEndpoint,
            smtpUser,
            smtpPass,
            FALLBACK_PRIMARY_TIMEOUT_MS,
          );
          this.fallbackTransporter = this.buildTransporter(
            this.fallbackEndpoint,
            smtpUser,
            smtpPass,
            MAIL_TIMEOUT_MS,
          );
        }
      } else {
        this.primaryEndpoint = {
          host: smtpHost,
          port: configuredPort,
          secure: configuredSecure,
        };
        this.transporter = this.buildTransporter(
          this.primaryEndpoint,
          smtpUser,
          smtpPass,
          MAIL_TIMEOUT_MS,
        );
      }
    }
  }

  onModuleInit(): void {
    const senderLabel = this.sender.email || '<unset>';
    if (this.brevoKey) {
      this.logger.log(
        `Mail transport: Brevo HTTP API (${this.brevoEndpoint}), sender=${senderLabel}`,
      );
      if (this.sender.email.toLowerCase().endsWith('.local')) {
        this.logger.warn(
          'Mail sender ends with .local; Brevo requires a verified sender address.',
        );
      }
      return;
    }

    if (this.transporter && this.primaryEndpoint) {
      this.logger.log(
        `Mail transport: SMTP (${this.primaryEndpoint.host}:${this.primaryEndpoint.port}, secure=${this.primaryEndpoint.secure}), sender=${senderLabel}`,
      );
      if (this.hasSmtpKeyInBrevoVar) {
        this.logger.warn(
          'BREVO_API_KEY holds an SMTP key (xsmtpsib-...); using SMTP transport instead of Brevo HTTP API.',
        );
      }
      return;
    }

    this.logger.warn(
      this.hasSmtpKeyInBrevoVar
        ? 'Mail transport unavailable: BREVO_API_KEY holds an SMTP key (xsmtpsib-...) without SMTP_HOST/SMTP_USER.'
        : 'Mail transport unavailable: set BREVO_API_KEY (xkeysib-...) or SMTP_HOST.',
    );
  }

  private buildTransporter(
    endpoint: SmtpEndpoint,
    user: string,
    pass: string,
    timeoutMs: number,
  ): Transporter {
    return nodemailer.createTransport({
      host: endpoint.host,
      port: endpoint.port,
      secure: endpoint.secure,
      connectionTimeout: timeoutMs,
      greetingTimeout: timeoutMs,
      socketTimeout: timeoutMs,
      auth: user && pass ? { user, pass } : undefined,
    });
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
      if (this.hasSmtpKeyInBrevoVar) {
        throw new Error(
          'BREVO_API_KEY holds an SMTP key (xsmtpsib-...); set a Brevo v3 REST API key (xkeysib-...) or configure SMTP_HOST and SMTP_USER.',
        );
      }
      throw new Error(
        'No mail transport configured. Set BREVO_API_KEY or SMTP_HOST.',
      );
    }
    await this.sendViaSmtp(msg);
  }

  private async sendViaSmtp(msg: Recipient): Promise<void> {
    if (!this.transporter) {
      throw new Error('No SMTP transport configured.');
    }
    const payload = {
      from: { name: this.sender.name, address: this.sender.email },
      to: msg.to,
      subject: msg.subject,
      text: msg.text,
      html: this.asHtml(msg.text),
    };
    try {
      await this.transporter.sendMail(payload);
    } catch (err) {
      if (this.fallbackTransporter && this.isSmtpConnectionError(err)) {
        this.logger.warn(
          `Primary SMTP (${this.primaryEndpoint?.host}:${this.primaryEndpoint?.port}) failed (${err instanceof Error ? err.message : String(err)}); retrying on port ${this.fallbackEndpoint?.port}.`,
        );
        await this.fallbackTransporter.sendMail(payload);
        return;
      }
      throw err;
    }
  }

  private isSmtpConnectionError(err: unknown): boolean {
    if (!err || typeof err !== 'object') return false;
    const code = (err as { code?: unknown }).code;
    if (typeof code === 'string' && SMTP_CONNECTION_ERROR_CODES.has(code)) {
      return true;
    }
    const msg = err instanceof Error ? err.message : '';
    return /\b(ETIMEDOUT|ECONNREFUSED|ECONNRESET|ESOCKET|ENETUNREACH|EHOSTUNREACH|timeout)\b/i.test(
      msg,
    );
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
      cleanEnv(process.env.BREVO_SENDER_EMAIL) ||
      cleanEnv(process.env.MAIL_FROM);
    const defaultName = cleanEnv(process.env.BREVO_SENDER_NAME) || 'Shuk';
    if (!raw) return { name: defaultName, email: '' };

    const match = /^\s*(?:"([^"]*)"|(.*?))\s*<([^>]+)>\s*$/.exec(raw);
    if (match) {
      return {
        name: (match[1] ?? match[2] ?? '').trim() || defaultName,
        email: cleanEnv(match[3]),
      };
    }
    return {
      name: defaultName,
      email: cleanEnv(raw),
    };
  }

  private assertSender(): void {
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(this.sender.email)) {
      throw new Error(
        'MAIL_FROM (or BREVO_SENDER_EMAIL) must be a valid email address',
      );
    }
    if (
      (this.brevoKey ||
        /(?:^|\.)(?:brevo|sendinblue)\.com$/i.test(
          this.primaryEndpoint?.host ?? '',
        )) &&
      this.sender.email.toLowerCase().endsWith('.local')
    ) {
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
