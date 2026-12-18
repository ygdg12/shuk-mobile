import { FcmPushProvider } from './push.provider';

describe('FcmPushProvider', () => {
  const keys = [
    'FCM_ENABLED',
    'FIREBASE_SERVICE_ACCOUNT',
    'FIREBASE_SERVICE_ACCOUNT_PATH',
    'FIREBASE_PROJECT_ID',
    'FIREBASE_CLIENT_EMAIL',
    'FIREBASE_PRIVATE_KEY',
  ];
  const saved = new Map<string, string | undefined>();

  beforeEach(() => {
    for (const k of keys) {
      saved.set(k, process.env[k]);
      delete process.env[k];
    }
  });

  afterEach(() => {
    for (const [k, v] of saved) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
    jest.restoreAllMocks();
  });

  it('stays disabled when FCM_ENABLED=false even if inline credentials exist', async () => {
    process.env.FCM_ENABLED = 'false';
    process.env.FIREBASE_SERVICE_ACCOUNT = JSON.stringify({
      project_id: 'shuk-b5429',
      client_email: 'bot@shuk-b5429.iam.gserviceaccount.com',
      private_key: '-----BEGIN PRIVATE KEY-----\\nABC\\n-----END PRIVATE KEY-----',
    });

    const provider = new FcmPushProvider({ find: jest.fn() } as never);
    await provider.onModuleInit();

    expect(provider.isReady).toBe(false);
  });

  it('parses quoted and base64-encoded service account JSON safely', async () => {
    const json = JSON.stringify({
      project_id: 'shuk-b5429',
      client_email: 'bot@shuk-b5429.iam.gserviceaccount.com',
      private_key: '-----BEGIN PRIVATE KEY-----\\nKEY\\n-----END PRIVATE KEY-----',
    });
    process.env.FIREBASE_SERVICE_ACCOUNT = `"${Buffer.from(json, 'utf8').toString('base64')}"`;

    const provider = new FcmPushProvider({ find: jest.fn() } as never);
    const loaded = (
      provider as unknown as {
        loadServiceAccount: () => {
          projectId: string;
          clientEmail: string;
          privateKey: string;
        } | null;
      }
    ).loadServiceAccount();

    expect(loaded).toEqual({
      projectId: 'shuk-b5429',
      clientEmail: 'bot@shuk-b5429.iam.gserviceaccount.com',
      privateKey: '-----BEGIN PRIVATE KEY-----\nKEY\n-----END PRIVATE KEY-----',
    });
  });

  it('strips outer quotes and expands escaped newlines on individual env vars', () => {
    process.env.FIREBASE_PROJECT_ID = '"shuk-b5429"';
    process.env.FIREBASE_CLIENT_EMAIL = "'bot@shuk-b5429.iam.gserviceaccount.com'";
    process.env.FIREBASE_PRIVATE_KEY = '"line1\\nline2"';

    const provider = new FcmPushProvider({ find: jest.fn() } as never);
    const loaded = (
      provider as unknown as {
        loadServiceAccount: () => {
          projectId: string;
          clientEmail: string;
          privateKey: string;
        } | null;
      }
    ).loadServiceAccount();

    expect(loaded).toEqual({
      projectId: 'shuk-b5429',
      clientEmail: 'bot@shuk-b5429.iam.gserviceaccount.com',
      privateKey: 'line1\nline2',
    });
  });
});

