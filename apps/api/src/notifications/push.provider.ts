import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DeviceToken } from '@shuk/shared';
import { existsSync, readFileSync } from 'fs';
import { resolve } from 'path';
import { In, Repository } from 'typeorm';

export abstract class PushProvider {
  readonly isReady?: boolean;
  abstract send(
    userId: string,
    title: string,
    body: string,
    data?: Record<string, string>,
  ): Promise<void>;
}

const ANDROID_NOTIFICATION_CHANNEL_ID = 'shuk_notifications';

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

type ServiceAccount = {
  projectId: string;
  clientEmail: string;
  privateKey: string;
};

/**
 * Delivers notifications to a member's registered devices through FCM.
 *
 * The provider is deliberately forgiving: with `FCM_ENABLED` unset (the dev
 * default) it is a no-op, so the API runs without any Firebase credentials.
 * Once enabled it needs a service account — supplied inline, as a file path,
 * or as individual fields — and a `device_tokens` row per install.
 */
@Injectable()
export class FcmPushProvider implements PushProvider, OnModuleInit {
  private readonly log = new Logger(FcmPushProvider.name);
  private admin: typeof import('firebase-admin') | null = null;
  private ready = false;

  constructor(
    @InjectRepository(DeviceToken)
    private readonly deviceTokens: Repository<DeviceToken>,
  ) {}

  async onModuleInit(): Promise<void> {
    const flag = cleanEnv(process.env.FCM_ENABLED).toLowerCase();
    const hasInlineCreds = Boolean(
      cleanEnv(process.env.FIREBASE_SERVICE_ACCOUNT) ||
        (cleanEnv(process.env.FIREBASE_PROJECT_ID) &&
          cleanEnv(process.env.FIREBASE_CLIENT_EMAIL) &&
          cleanEnv(process.env.FIREBASE_PRIVATE_KEY)),
    );
    if (flag === 'false' || (flag !== 'true' && !hasInlineCreds)) {
      this.log.log('FCM disabled (set FCM_ENABLED=true and Firebase credentials to enable push)');
      return;
    }
    const account = this.loadServiceAccount();
    if (!account) {
      this.log.warn(
        'FCM enabled but no valid service account found; push notifications are disabled. Set FIREBASE_SERVICE_ACCOUNT or FIREBASE_PROJECT_ID/CLIENT_EMAIL/PRIVATE_KEY.',
      );
      return;
    }
    try {
      // Loading firebase-admin eagerly costs a noticeable chunk of the 512 MB
      // free-tier budget, so only pull it in when push is actually enabled.
      // eslint-disable-next-line @typescript-eslint/no-var-requires
      const admin = require('firebase-admin') as typeof import('firebase-admin');
      if (!admin.apps.length) {
        admin.initializeApp({
          credential: admin.credential.cert({
            projectId: account.projectId,
            clientEmail: account.clientEmail,
            privateKey: account.privateKey,
          }),
        });
      }
      this.admin = admin;
      this.ready = true;
      this.log.log(
        `FCM push provider initialised (project=${account.projectId}, client=${account.clientEmail})`,
      );
    } catch (err) {
      this.log.error({ err }, 'Failed to initialise FCM');
    }
  }

  get isReady(): boolean {
    return this.ready;
  }

  async send(
    userId: string,
    title: string,
    body: string,
    data: Record<string, string> = {},
  ): Promise<void> {
    const admin = this.admin;
    if (!this.ready || !admin) return;

    const rows = await this.deviceTokens.find({ where: { userId } });
    if (!rows.length) return;

    const tokens = rows.map((r) => r.token);
    try {
      const res = await admin.messaging().sendEachForMulticast({
        tokens,
        notification: { title, body },
        data,
        android: {
          priority: 'high',
          notification: {
            channelId: ANDROID_NOTIFICATION_CHANNEL_ID,
            sound: 'default',
            defaultVibrateTimings: true,
            clickAction: 'FLUTTER_NOTIFICATION_CLICK',
          },
        },
        apns: {
          headers: { 'apns-priority': '10' },
          payload: { aps: { sound: 'default' } },
        },
      });

      const stale: string[] = [];
      res.responses.forEach((r, i) => {
        if (r.success) return;
        const code = r.error?.code ?? '';
        if (
          code === 'messaging/registration-token-not-registered' ||
          code === 'messaging/invalid-registration-token'
        ) {
          stale.push(tokens[i]);
        } else {
          this.log.warn(
            { userId, code, message: r.error?.message },
            'FCM send failed',
          );
        }
      });
      if (stale.length) {
        await this.deviceTokens.delete({ token: In(stale) });
        this.log.debug(`Pruned ${stale.length} stale FCM token(s)`);
      }
    } catch (err) {
      this.log.error({ err, userId }, 'FCM send threw');
    }
  }

  private loadServiceAccount(): ServiceAccount | null {
    const inline = cleanEnv(process.env.FIREBASE_SERVICE_ACCOUNT);
    if (inline) {
      return this.parse(inline, 'FIREBASE_SERVICE_ACCOUNT');
    }

    const path = cleanEnv(process.env.FIREBASE_SERVICE_ACCOUNT_PATH);
    if (path) {
      // The API runs with different working directories (repo root via
      // `pnpm api:dev`, `apps/api` inside Docker), so try the path as given
      // and relative to a couple of well-known bases.
      const candidates = [
        path,
        resolve(process.cwd(), path),
        resolve(process.cwd(), '../../', path),
        resolve(process.cwd(), '../', path),
      ];
      const found = candidates.find((c) => existsSync(c));
      if (found) {
        try {
          return this.parse(readFileSync(found, 'utf8'), found);
        } catch (err) {
          this.log.error({ err, path: found }, 'Could not read FCM service account file');
        }
      } else {
        this.log.warn(
          `FIREBASE_SERVICE_ACCOUNT_PATH set but no file found at: ${candidates.join(', ')}`,
        );
      }
    }

    const projectId = cleanEnv(process.env.FIREBASE_PROJECT_ID);
    const clientEmail = cleanEnv(process.env.FIREBASE_CLIENT_EMAIL);
    const privateKey = cleanEnv(process.env.FIREBASE_PRIVATE_KEY);
    if (projectId && clientEmail && privateKey) {
      return {
        projectId,
        clientEmail,
        // Env vars usually carry the key with escaped newlines.
        privateKey: privateKey.replace(/\\\\n/g, '\n').replace(/\\n/g, '\n'),
      };
    }

    return null;
  }

  private parse(raw: string, source: string): ServiceAccount | null {
    let text = raw.trim();
    if (!text.startsWith('{')) {
      try {
        const decoded = Buffer.from(text, 'base64').toString('utf8').trim();
        if (decoded.startsWith('{')) text = decoded;
      } catch {
        // Not base64; fall through to JSON.parse for logging.
      }
    }
    try {
      const json = JSON.parse(text) as Record<string, string>;
      const projectId = (json.project_id ?? json.projectId ?? '').trim();
      const clientEmail = (json.client_email ?? json.clientEmail ?? '').trim();
      const privateKey = (json.private_key ?? json.privateKey ?? '').trim();
      if (!projectId || !clientEmail || !privateKey) {
        this.log.error(`Service account from ${source} is missing required fields`);
        return null;
      }
      return {
        projectId,
        clientEmail,
        privateKey: privateKey.replace(/\\\\n/g, '\n').replace(/\\n/g, '\n'),
      };
    } catch (err) {
      this.log.error({ err, source }, 'Invalid FCM service account JSON');
      return null;
    }
  }
}
