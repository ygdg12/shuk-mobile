import 'express-session';

declare module 'express-session' {
  interface SessionData {
    adminId?: string;
    adminEmail?: string;
    adminRole?: string;
    csrfToken?: string;
    totpPendingSecret?: string;
  }
}
