# __APP_NAME__

Next.js (frontend) + NestJS/Prisma (backend) + Postgres, local dev via OrbStack + Doppler.

## Run

```bash
doppler run -- docker compose up
```

- Frontend: https://__APP_NAME__.local
- API: https://__APP_NAME__-api.local
- Health check: `GET /health` on the backend.
  - Local: https://__APP_NAME__-api.local/health
  - Deployed: `<app-url>/api/health` — the backend is served under `/api` and App Platform
    strips that prefix, so the route in the code stays `/health`.

## Secrets — Doppler only

Secrets live in Doppler, **never** in a committed `.env`.

- Doppler project: **`__DOPPLER_PROJECT__`** (config `dev`)
- Add a secret: `doppler secrets set KEY=value -p __DOPPLER_PROJECT__ -c dev`

## Prisma

Runs inside the backend container (the database is only reachable there), with the stack up:

```bash
doppler run -- docker compose exec -w /app/services/backend backend npx prisma migrate dev
```

## Deploy (DigitalOcean)

1. **squidinfra** — registry + `.do/app.yaml` (App Platform spec + managed Postgres).
2. **squidci** — GitHub Actions: push to `main` → 4 parallel checks → build amd64 images → push to DOCR → deploy.

Secrets stay in Doppler (`prd` config) and are injected at deploy — never committed to `.do/app.yaml`.

3. **squidmon** — New Relic APM + Browser monitoring, structured logs, a synthetic check on `<app-url>/api/health`, dashboard, and alerts.
