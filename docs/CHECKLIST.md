# Shuk — verification checklist

Use this after clone, Docker changes, or when something “doesn’t load”. Tick items in order.

## 1. Environment

- [ ] Copied `.env.example` → `.env` at repo root
- [ ] `JWT_ACCESS_SECRET` and `JWT_REFRESH_SECRET` are at least 32 characters
- [ ] **Host ports** (change if “port already allocated”):
  - `POSTGRES_HOST_PORT` (default `15432`)
  - `REDIS_HOST_PORT` (default `6380` — try `6381` if Docker fails)
  - `API_HOST_PORT` (default `3021`)
  - `ADMIN_HOST_PORT` (default `3001` — try `3002` if busy)
- [ ] After changing ports, update `API_URL`, `CORS_ORIGINS`, and Flutter `API_BASE_URL` to match

## 2. Docker stack

- [ ] Docker Desktop is running
- [ ] `docker compose ps` shows **api** and **admin** as **Up** (not only postgres/minio)
- [ ] If `docker compose up` fails on Redis/API/admin ports, set alternate ports in `.env` and retry
- [ ] First time: `pnpm docker:migrate` and `pnpm docker:seed` (or `make migrate-docker` / `make seed-docker`)

### Quick health URLs (replace ports from your `.env`)

| Check | URL | Expected |
|--------|-----|----------|
| API health | `http://localhost:3021/api/v1/health` | JSON `{ "status": "ok" }` |
| API root | `http://localhost:3021/` | JSON with `adminPortal` link (not HTML) |
| Admin health | `http://localhost:3001/health` | JSON `service: admin` |
| Admin login | `http://localhost:3011/` (or `ADMIN_HOST_PORT`) | HTML login page |
| Swagger | `http://localhost:3021/api/docs` | Swagger UI (if `SWAGGER_ENABLED=true`) |
| Mailhog | `http://localhost:8025` | Mail UI |

**“Cannot GET /” on the API port** — Normal if you open `http://localhost:3021/` expecting the admin UI. Admin is on **`ADMIN_HOST_PORT`** (3001), not the API port.

## 3. Backend (API) — implemented

- [ ] Auth: signup → verify → username → login / refresh
- [ ] Communities: list, create, join, rules
- [ ] Posts: text/link/image/video/poll, community listing
- [ ] Media: presigned upload URL (MinIO)
- [ ] Comments, votes, feed (home/popular/new)
- [ ] Users profile, save/hide posts
- [ ] Search `GET /api/v1/search?q=`
- [ ] Notifications REST + WebSocket `/notifications`
- [ ] Reports + community moderation endpoints
- [ ] Payments mock + lo_keys + rooms (REST + WS `/rooms`)
- [ ] Unit tests: `pnpm --filter @shuk/api test`

## 4. Admin portal — implemented

- [ ] Session login `POST /auth/login` (credentials: `include` in browser)
- [ ] Optional TOTP when enabled on admin user
- [ ] Pages: `/`, `/dashboard`, `/users`, `/reports`, `/audit`
- [ ] Suspend user → writes audit log
- [ ] Seed admin: `admin@shuk.local` / `Admin123!change`

## 5. Mobile (Flutter) — implemented

- [ ] Auth, communities, create post, feed tabs
- [ ] Post detail, comments, votes, profile
- [ ] Search & notifications screens (API must be reachable from device/emulator)

## 6. Not fully automated (optional / ops)

- [ ] Real payment provider (mock only in dev)
- [ ] FCM push (`FCM_ENABLED=true` + Firebase config)
- [ ] Full admin role matrix & platform settings UI
- [ ] k6 load test: `k6 run loadtests/smoke.js -e API_URL=http://localhost:3021`

## 7. Troubleshooting

| Symptom | Likely cause | Fix |
|---------|----------------|-----|
| Cannot GET `/` on **3021** | Hitting API, not admin | Open `http://localhost:3001/` (or `ADMIN_HOST_PORT`) |
| Admin blank / connection refused | Admin container not running | `docker compose up -d --build api admin`; check `docker compose logs admin` |
| `exec /entrypoint.sh: no such file` in logs | CRLF in shell scripts (Windows) | Re-clone or ensure `docker/*.sh` use LF; rebuild: `docker compose build --no-cache api admin` |
| Port 3001 shows wrong app / Cannot GET | Port taken by another process | Set `ADMIN_HOST_PORT=3002` in `.env`, open that URL |
| Admin login OK but redirect loops | Session cookie blocked | Use same host as `ADMIN_URL`; check `ADMIN_SESSION_SECRET` set |
| API 500 / DB errors | Migrations not run | `pnpm docker:migrate` |
| Flutter network error | Wrong API URL | Emulator: `10.0.2.2:3021`; physical device: LAN IP + firewall |
| Flutter `ERR_CONNECTION_REFUSED` | API not listening on 3021 | `docker compose ps` → **api** Up; or `pnpm api:dev` with infra in Docker |
| Port bind errors | Another app using port | Change `*_HOST_PORT` in `.env`, recreate containers |
