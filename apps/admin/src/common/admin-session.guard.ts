import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { Request, Response } from 'express';
import { redirectPath } from './security.util';

@Injectable()
export class AdminSessionGuard implements CanActivate {
  canActivate(context: ExecutionContext): boolean {
    const req = context.switchToHttp().getRequest<Request>();
    const res = context.switchToHttp().getResponse<Response>();
    if (req.session?.adminId) {
      return true;
    }
    if (req.path.startsWith('/actions') || req.path.startsWith('/api/')) {
      throw new UnauthorizedException('Admin session required');
    }
    res.redirect(redirectPath('/'));
    return false;
  }
}
