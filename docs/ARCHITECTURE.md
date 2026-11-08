# Architecture — Shuk (Community Discussion Platform)

## Implementation plan (Step 1)

### High-level architecture

```mermaid
flowchart TB
  subgraph clients [Clients]
    Flutter[Flutter app]
    AdminUI[Admin SSR UI]
  end
  subgraph services [Services]
    API[NestJS API :3000]
    Admin[NestJS Admin :3001]
  end
  subgraph data [Data and infra]
    PG[(PostgreSQL 16)]
    Redis[(Redis)]
    MinIO[(MinIO / S3)]
    Mail[SMTP / Mailhog]
  end
  Flutter -->|REST + WS| API
  AdminUI --> Admin
  API --> PG
  Admin --> PG
  API --> Redis
  Admin --> Redis
  API --> MinIO
  API --> Mail
```

Both `api` and `admin` share PostgreSQL and `@shuk/shared` entities; separate JWT/session realms.

### Folder tree (target)

See repository root — `apps/api`, `apps/admin`, `apps/mobile`, `libs/shared`, `docker/`, `docs/`.

### Database ERD (core)

```mermaid
erDiagram
  users ||--o| user_profiles : has
  users ||--o{ refresh_tokens : has
  users ||--o{ community_members : joins
  communities ||--o{ community_members : has
  communities ||--o{ posts : contains
  users ||--o{ posts : authors
  posts ||--o{ comments : has
  comments ||--o{ comments : replies
  users ||--o{ votes : casts
  posts ||--o{ votes : receives
  users ||--o{ user_preferences : interests
  users ||--o{ rooms : creates
  rooms ||--o{ room_participants : has
  rooms ||--o{ messages : contains
  users ||--o{ lo_keys : owns
  lo_key_packages ||--o{ payments : sold_via
```

Full table list: `users`, `user_profiles`, `user_preferences`, `refresh_tokens`, `email_verifications`, `password_resets`, `communities`, `community_rules`, `community_members`, `community_bans`, `posts`, `post_media`, `polls`, `poll_options`, `poll_votes`, `comments`, `votes`, `saved_posts`, `hidden_posts`, `follows`, `blocks`, `notifications`, `notification_settings`, `reports`, `moderation_actions`, `rooms`, `room_participants`, `room_invitations`, `messages`, `lo_keys`, `lo_key_packages`, `payments`, `admin_users`, `admin_audit_logs`, `platform_settings`, `ip_blocklist`.

### Phase timeline

| Phase | Scope | Est. |
|-------|--------|------|
| 1 | Foundation, auth, Flutter shell | Week 1–2 |
| 2 | Communities & posts | Week 3–4 |
| 3 | Comments, votes, feed, ranking | Week 5 |
| 4 | Search & notifications | Week 6 |
| 5 | Moderation & reporting | Week 7 |
| 6 | Rooms & payments | Week 8–9 |
| 7 | Admin portal | Week 10–11 |
| 8 | Hardening, prod, CI | Week 12 |

### Risks

- **Scope**: Full PRD is multi-month; phased delivery with working gates is mandatory.
- **WebSocket scale**: Redis adapter required before multi-instance prod.
- **Media pipeline**: Quarantine/scan adds async complexity early in Phase 2.
- **Room encryption**: Key rotation and compliance need explicit runbooks (`SECURITY.md`).

### Ranking

Pluggable `RankingStrategy`: default `comment_count DESC`, `created_at DESC` tie-break; optional time-decay behind `RANKING_TIME_DECAY_ENABLED`.
