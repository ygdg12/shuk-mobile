import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { Response } from 'express';

@Catch()
export class HttpExceptionFilter implements ExceptionFilter {
  private readonly log = new Logger('HttpExceptionFilter');

  catch(exception: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();

    if (exception instanceof HttpException) {
      const status = exception.getStatus();
      const res = exception.getResponse();
      const message =
        typeof res === 'string'
          ? res
          : ((res as { message?: string | string[] }).message ?? exception.message);
      const details = Array.isArray(message) ? message : undefined;
      const msg = Array.isArray(message) ? message.join('; ') : message;
      const explicitCode = typeof res === 'object' && res !== null
        ? (res as { code?: unknown }).code
        : undefined;
      response.status(status).json({
        statusCode: status,
        code: typeof explicitCode === 'string' ? explicitCode : exception.name,
        message: msg,
        ...(details ? { details } : {}),
      });
      return;
    }

    // Non-HTTP exceptions are bugs, not client errors: without this log the
    // 500 body is the only trace and the stack never reaches the console.
    this.log.error(
      exception instanceof Error ? exception.stack : String(exception),
    );
    response.status(HttpStatus.INTERNAL_SERVER_ERROR).json({
      statusCode: HttpStatus.INTERNAL_SERVER_ERROR,
      code: 'INTERNAL_ERROR',
      message: 'Internal server error',
    });
  }
}
