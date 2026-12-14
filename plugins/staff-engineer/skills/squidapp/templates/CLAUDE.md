# __APP_NAME__

Next.js (frontend) + NestJS/Prisma (backend) + Postgres. Local dev via Docker Compose + Doppler. Use `npm run local` from macOS, Linux or Windows through WSL2 and use the printed addresses.

## Run dependency / prisma / build commands INSIDE the container

Production and the dev containers run Linux. Native deps
(esbuild, prisma engines, bcrypt, etc.) are platform-specific, so installing on
the host produces binaries that break in the container and in prod. **Always run
`npm install`, `npm i <pkg>`, and `prisma` inside the running container** so the
installed binaries match production.

```bash
# add/update deps (pick the service)
docker compose exec backend  npm i <pkg>
docker compose exec frontend npm i <pkg>

# prisma (needs the DB env → go through doppler run; -w: the schema lives in the backend package)
doppler run -- docker compose exec -w /app/services/backend backend npx prisma migrate dev
doppler run -- docker compose exec -w /app/services/backend backend npx prisma generate
```

The backend is an ES module (`"type": "module"`): relative imports carry the `.js`
suffix (`import { X } from './x.js'`), also in `.ts` files.

`node_modules` are container-only anonymous volumes (see `docker-compose.yml`) —
the host copy is never used, which is why host installs are pointless here.

## Database migrations — expand, then contract

`prisma migrate dev` (above) creates a migration in `services/backend/prisma/migrations/`;
**commit it with the schema change**. In production every deploy runs
`services/backend/migrate.sh` (`prisma migrate deploy`) once, before the new backend rolls
out; a failing migration fails the deploy and the previous version keeps serving. CI applies
every migration to an empty Postgres and fails when `schema.prisma` has changes no
migration covers (you forgot `migrate dev`).

During a rollout the old and the new code run against the same schema, and a rollback brings
the old code back without undoing the migration. So:

1. Every migration must work with the code of the **previous** release.
2. Renames and type changes take three releases: add the new column (expand) → write both,
   read the new one, backfill → drop the old one (contract) once no deployed code reads it.
3. A new `NOT NULL` column gets a default, or is added nullable, backfilled, then constrained.
4. Indexes on tables that already hold data: `CREATE INDEX CONCURRENTLY`, in a migration of
   their own.
5. Data backfills never go in a schema migration: run them as a job (or an Inngest
   function), in batches.
6. A migration that fails halfway is NOT rolled back: its earlier statements stay applied and
   every later deploy stops (Prisma P3009) until someone undoes them and runs
   `prisma migrate resolve --rolled-back <migration>`. Keep migrations small, one change each.

CI's migration lint rejects `DROP TABLE/COLUMN`, renames, `ALTER COLUMN … TYPE / SET NOT
NULL`, an index without `CONCURRENTLY`, `TRUNCATE`, a `DELETE` without `WHERE` and
`CREATE SCHEMA` in a new migration. Create migrations with `prisma migrate dev`, not by hand. When one is really intended, add a line to that `migration.sql` saying why:
`-- squid: destructive-ok <reason>` — the decision is then reviewed in the same diff.

## Secrets

In Doppler only (project `__DOPPLER_PROJECT__`, config `dev`) — never a committed
`.env`. Every run that needs secrets is `doppler run -- …`.

## Logging — New Relic

The backend uses pino (`nestjs-pino`); New Relic forwards those logs to NR Logs
when `NEW_RELIC_LICENSE_KEY` is set (otherwise they just go to stdout — the code
is always there, the agent is dormant without keys). The agent is **preloaded in
`services/backend/start.sh`** (prod): `node --import newrelic/esm-loader.mjs -r newrelic …`,
what New Relic documents for an ES-module app; its config is `newrelic.cjs`. Never
add an in-app `require('newrelic')` / `import`, it loads too late to instrument.
**As you write backend code,
log everything**: `debug` for flow/state, `info` for meaningful events, and
`error` for every caught failure (with the error object). Inject the logger
(`PinoLogger` / Nest `Logger`) rather than using `console.*` so the lines reach NR.

## Worklog — `docs/work/log-YYYY-MM-DD.md`

Keep a running daily worklog as the app is developed.

1. **Get the real system date — never guess it:** `date +%F`.
2. Create or append to `docs/work/log-<that-date>.md`.
3. Log continuously: what we did, what we learned, what worked, what didn't.
   Append entries at natural checkpoints **automatically**, and always when the
   user says to log work. One file per day; append, don't rewrite earlier entries.
