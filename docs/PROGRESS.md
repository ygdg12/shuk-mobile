# Shuk — progress

All eight phases from the build spec are implemented at a **dev-ready** level.

| Phase | Status | Notes |
|-------|--------|--------|
| 1 Foundation | ✅ | Monorepo, Docker, auth, communities, CI |
| 2 Media & polls | ✅ | MinIO, BullMQ, poll/image/video posts |
| 3 Social core | ✅ | Comments, votes, feeds, Flutter |
| 4 Search & notifications | ✅ | REST + WS; FCM stub |
| 5 Moderation & reports | ✅ | Queue + mod actions |
| 6 Payments & rooms | ✅ | Mock payments, lo_keys, room REST + WS |
| 7 Admin portal | ✅ | Session login, TOTP-ready, users/reports/audit |
| 8 Hardening | ✅ | k6 smoke, prod compose, security doc |

**Run:** [RUN.md](./RUN.md) · **Verify:** [CHECKLIST.md](./CHECKLIST.md)

Optional follow-ups: real payment provider, FCM credentials, deeper admin UI, 80% test coverage gate.
