# Security mitigations

| Threat | Mitigation |
|--------|------------|
| Account takeover | Argon2id passwords; refresh rotation + reuse revokes token family |
| Brute force login | Redis rate limits (API); Throttler on admin (60 req/min) |
| XSS | Store raw content; escape on output; CSP on admin |
| SQL injection | TypeORM parameterized queries only |
| Malicious uploads | MIME allowlist + magic bytes; quarantine bucket; size caps |
| Vote manipulation | DB unique (user, target); velocity limits; admin flags |
| Scraping | Rate limits; pagination caps |
| Room privacy | AES at-rest for messages; signed expiring invite links; 2-participant ACL; WS auth via JWT |
| Admin abuse | Separate realm; session cookie (httpOnly, sameSite); TOTP 2FA; immutable audit log |
| Secrets in repo | `.env` only; `.env.example` without secrets |
| CSRF (admin) | SameSite=lax session cookie; state-changing admin API requires session |

## Phase 8 checklist

- [x] Admin sessions + audit on login/logout/suspend
- [x] Helmet + CSP on API and admin
- [x] Push notifications behind `FCM_ENABLED` stub (no keys in repo)
- [x] Production compose with nginx reverse proxy and resource limits
- [x] k6 smoke load test for health + search
- [ ] Penetration test / full coverage gates (operational, not code)

## Push (FCM)

Set `FCM_ENABLED=true` only when Firebase credentials are configured. Default is off; live delivery uses WebSocket notifications.
