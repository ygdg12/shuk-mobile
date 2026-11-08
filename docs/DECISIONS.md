# Architecture decisions

| Date | Decision | Rationale |
|------|----------|-----------|
| 2026-09-29 | Monorepo package manager: **pnpm** workspaces | Fast installs, strict deps, common in NestJS monorepos |
| 2026-09-29 | Shared package name `@shuk/shared` | Clear scope for TypeORM entities and DTOs |
| 2026-09-29 | Comment threading via **materialized path** (`ltree`-style text path) | Single-query thread loads; simpler than adjacency-only |
| 2026-09-29 | Email verification default: **OTP** (6 digits, 15 min TTL) | Configurable via `EMAIL_VERIFICATION_MODE` |
| 2026-09-29 | API error envelope: `{ statusCode, code, message, details? }` | Consistent client handling |
| 2026-09-29 | Swagger enabled in dev/staging via `SWAGGER_ENABLED` | Disabled in production by default |
