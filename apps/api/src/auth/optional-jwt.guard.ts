import { CanActivate, ExecutionContext, Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { AuthRequest } from './jwt-auth.guard';

@Injectable()
export class OptionalJwtAuthGuard implements CanActivate {
  constructor(private jwt: JwtService) {}

  canActivate(context: ExecutionContext): boolean {
    const req = context.switchToHttp().getRequest<AuthRequest>();
    const header = req.headers.authorization;
    if (!header?.startsWith('Bearer ')) return true;
    try {
      req.user = this.jwt.verify(header.slice(7), {
        secret: process.env.JWT_ACCESS_SECRET,
      }) as AuthRequest['user'];
    } catch {
      // Visitor continues without user context
    }
    return true;
  }
}
