.PHONY: up up-infra up-all down logs-api logs-admin migrate seed migrate-docker seed-docker rebuild-api rebuild-admin

# Full dev stack (Postgres, Redis, MinIO, Mailhog, API, admin)
up:
	docker compose up -d --build

up-all: up

# Infra only (run API/admin on host with pnpm)
up-infra:
	docker compose up -d postgres redis minio mailhog

down:
	docker compose down

logs-api:
	docker compose logs -f api

logs-admin:
	docker compose logs -f admin

rebuild-api:
	docker compose up -d --build api

rebuild-admin:
	docker compose up -d --build admin

# Migrations / seed from host (uses .env host ports for Postgres)
migrate:
	pnpm migrate

seed:
	pnpm seed

# Migrations / seed inside the API container (uses Docker network)
migrate-docker:
	docker compose run --rm api pnpm migration:run

seed-docker:
	docker compose run --rm api pnpm seed

test:
	pnpm test

lint:
	pnpm lint
