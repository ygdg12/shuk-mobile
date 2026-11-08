import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Request } from 'express';

export interface AuthRequest extends Request {
  user?: { sub: string; username?: string; purpose?: string };
}

@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(private jwt: JwtService) {}

  canActivate(context: ExecutionContext): boolean {
    const req = context.switchToHttp().getRequest<AuthRequest>();
    const header = req.headers.authorization;
    if (!header?.startsWith('Bearer ')) {
      throw new UnauthorizedException('Missing bearer token');
    }
    try {
      req.user = this.jwt.verify(header.slice(7), {
        secret: process.env.JWT_ACCESS_SECRET,
      }) as AuthRequest['user'];
      return true;
    } catch {
      throw new UnauthorizedException('Invalid token');
    }
  }
}

@Injectable()
export class RegistrationTokenGuard implements CanActivate {
  constructor(private jwt: JwtService) {}

  canActivate(context: ExecutionContext): boolean {
    const req = context.switchToHttp().getRequest<AuthRequest>();
    const header = req.headers.authorization;
    if (!header?.startsWith('Bearer ')) {
      throw new UnauthorizedException('Missing bearer token');
    }
    try {
      const payload = this.jwt.verify(header.slice(7), {
        secret: process.env.JWT_ACCESS_SECRET,
      }) as { sub: string; purpose?: string };
      if (payload.purpose !== 'username') {
        throw new UnauthorizedException('Invalid registration token');
      }
      req.user = payload;
      return true;
    } catch {
      throw new UnauthorizedException('Invalid registration token');
    }
  }
}
