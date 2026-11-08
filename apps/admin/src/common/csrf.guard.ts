import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { Request, Response } from 'express';
import { ensureCsrfToken, verifyCsrfToken } from './security.util';

/**
 * Double-submit CSRF protection for every state-changing request.
 *
 * A token lives in the session and is echoed back on each page (a meta tag the
 * forms read and resend as X-CSRF-Token). Safe methods mint it; unsafe methods
 * must present it. This closes the login/logout/admin-action endpoints that
 * previously relied on SameSite alone.
 */
@Injectable()
export class CsrfGuard implements CanActivate {
  canActivate(context: ExecutionContext): boolean {
    const req = context.switchToHttp().getRequest<Request>();
    const res = context.switchToHttp().getResponse<Response>();

    const safe = ['GET', 'HEAD', 'OPTIONS'];
    if (safe.includes(req.method)) {
      ensureCsrfToken(req.session, res);
      return true;
    }

    const csrfToken =
      typeof req.headers['x-csrf-token'] === 'string'
        ? req.headers['x-csrf-token']
        : (req.body as Record<string, unknown> | undefined)?.['_csrf'];
    if (!verifyCsrfToken(req.session, csrfToken)) {
      throw new ForbiddenException('CSRF token mismatch');
    }
    return true;
  }
}