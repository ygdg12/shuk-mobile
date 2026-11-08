# How to run Shuk

## 1. Docker (API + admin + infra) — recommended

```bash
cp .env.example .env
```

Edit `.env` if ports conflict (common on Windows):

```env
POSTGRES_HOST_PORT=15432
REDIS_HOST_PORT=6381
API_HOST_PORT=3021
ADMIN_HOST_PORT=3011
API_URL=http://localhost:3021
ADMIN_URL=http://localhost:3011
CORS_ORIGINS=http://localhost:3021,http://localhost:3011
```

Start:

```bash
pnpm docker:up
pnpm docker:migrate
pnpm docker:seed
docker compose ps
```

Both **api** and **admin** must be **Up**.

| What | URL |
|------|-----|
| **Admin login (HTML)** | http://localhost:3011/ (your `ADMIN_HOST_PORT`) |
| API health | http://localhost:3021/api/v1/health |
| Swagger | http://localhost:3021/api/docs |
| Mailhog | http://localhost:8025 |

**Admin:** `admin@shuk.local` / `Admin123!change`

**“Cannot GET /” on the API port** — You opened the API (`3021`), not admin. Admin is on `ADMIN_HOST_PORT`.

Logs: `docker compose logs -f api` · `docker compose logs -f admin`

---

## 2. Host-only API/admin (Docker infra only)

```bash
make up-infra
pnpm install
pnpm --filter @shuk/shared build
pnpm migrate && pnpm seed
pnpm api:dev
pnpm admin:dev
```

Use host DB ports in `.env`: `POSTGRES_PORT=15432`, `REDIS_PORT=6381`.

---

## 3. Flutter

```bash
cd apps/mobile
flutter pub get
```

**Chrome / Windows desktop (API on same PC):**

```bash
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3021
```

**Android emulator:**

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3021
```

**iOS simulator:**

```bash
flutter run --dart-define=API_BASE_URL=http://localhost:3021
```

Before signup works, confirm the API is up: http://localhost:3021/api/v1/health

**Physical device (same Wi‑Fi):** use your PC’s LAN IP instead of `localhost`.

Demo user: `demo@shuk.local` / `Demo1234!` · community `tech-talk`

---

## Checklist

See [CHECKLIST.md](./CHECKLIST.md) for a full verification list.
