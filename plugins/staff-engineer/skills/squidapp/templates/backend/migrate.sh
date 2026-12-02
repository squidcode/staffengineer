#!/bin/sh
# Apply the committed Prisma migrations (`prisma migrate deploy`), once per deployment.
# In production this is App Platform's PRE_DEPLOY job `migrate` (see .do/app.yaml): it runs
# from the SAME image and commit as the backend, before the new backend version rolls out, and
# a non-zero exit fails the deployment, so the previous version keeps serving.
#
# Every line it prints for a machine is one JSON event: migrate_start, migrate_waiting,
# migrate_ok, migrate_failed. `restore_point` is the UTC time just before anything was applied:
# what a point-in-time restore needs if a migration has to be undone.
#
# Connection: MIGRATE_DATABASE_URL when set (a DIRECT connection, never a PgBouncer pool:
# advisory locks and some DDL do not work through one), else DATABASE_URL (the App Platform
# binding). Doppler cannot override either: `--preserve-env` keeps the values already in the
# environment, even if someone also put them in the Doppler config.
# MIGRATE_WAIT_SECONDS (default 60): how long to retry the first connection. On an app's
# first deploy the database may still be coming up.
set -u

if [ -n "${DOPPLER_TOKEN:-}" ] && [ -z "${DOPPLER_WRAPPED:-}" ]; then
  export DOPPLER_WRAPPED=1
  exec doppler run --preserve-env="DATABASE_URL,MIGRATE_DATABASE_URL" -- env -u DOPPLER_TOKEN sh "$0" "$@"   # the job never holds the token
fi
if [ -n "${INFISICAL_TOKEN:-}" ]; then   # Infisical: the same, through .squid/secrets.mjs (drops the token)
  exec node "$(dirname "$0")/../../.squid/secrets.mjs" run --preserve-env="DATABASE_URL,MIGRATE_DATABASE_URL" -- sh "$0" "$@"
fi

cd "$(dirname "$0")" || exit 1   # the backend package: prisma/, the prisma config file
doppler="unset"; [ -n "${DOPPLER_WRAPPED:-}" ] && doppler="set"
source=MIGRATE_DATABASE_URL; [ -n "${MIGRATE_DATABASE_URL:-}" ] || source=DATABASE_URL
url="${MIGRATE_DATABASE_URL:-${DATABASE_URL:-}}"
wait_s="${MIGRATE_WAIT_SECONDS:-60}"
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
event() { printf '{"event":"%s","time":"%s"%s}\n' "$1" "$(now)" "${2:-}"; }   # event <name> [,"k":"v"…]
failed() { event migrate_failed ",\"reason\":\"$1\",\"rc\":$2"; exit "$2"; }
prisma() { DATABASE_URL="$url" npx --no -- prisma "$@"; }

event migrate_start ",\"url_from\":\"$source\",\"doppler\":\"$doppler\",\"sha\":\"${GIT_SHA:-}\""
[ -n "$url" ] || failed no_database_url 2
if [ ! -d prisma/migrations ]; then
  event migrate_ok ',"applied":"none","note":"no prisma/migrations directory"'
  exit 0
fi

# Wait for the database: `SELECT 1` until it answers or MIGRATE_WAIT_SECONDS have passed.
deadline=$(( $(date +%s) + wait_s ))
until echo 'SELECT 1;' | prisma db execute --stdin >/tmp/migrate-ping.log 2>&1; do
  if [ "$(date +%s)" -ge "$deadline" ]; then
    tail -n 5 /tmp/migrate-ping.log >&2
    failed db_unreachable 3
  fi
  event migrate_waiting ',"reason":"database not reachable yet"'
  sleep 3
done

# What is pending or failed, for the deploy log. Non-zero when something is pending: expected.
prisma migrate status || true

restore_point="$(now)"
if prisma migrate deploy; then
  event migrate_ok ",\"restore_point\":\"$restore_point\""
else
  rc=$?
  event migrate_failed ",\"reason\":\"migrate_deploy\",\"restore_point\":\"$restore_point\",\"rc\":$rc"
  echo "A failed migration blocks every later deploy (Prisma P3009) until it is resolved:" >&2
  echo "  undo what it applied, then: npx prisma migrate resolve --rolled-back <migration>" >&2
  echo "  or finish it by hand, then: npx prisma migrate resolve --applied <migration>" >&2
  exit "$rc"
fi
