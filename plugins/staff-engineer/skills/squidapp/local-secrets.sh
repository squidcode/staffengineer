#!/usr/bin/env bash
set -euo pipefail
# The local Infisical of an EXISTING squidapp with `secrets: infisical` (.squid/config.yml):
# a fresh clone, a reset volume, or an app squidsecrets moved to Infisical. Idempotent, never
# prompts. Run from the app root.
#   usage: local-secrets.sh [app-name]
# Starts the compose services secrets / secrets-db / secrets-redis (adds them when missing),
# bootstraps the instance once, ensures the dev config and seeds squidapp's dev defaults
# (POSTGRES_PASSWORD, DATABASE_URL, CORS_ORIGINS) only where absent, and writes the read-only
# dev credential `npm run secrets --` uses. Local dev values are per machine: nothing is shared.
DIR="$(cd "$(dirname "$0")" && pwd -P)"
. "$DIR/../lib/squid.sh"
. "$DIR/../lib/secrets.sh"
. "$DIR/infisical-local.sh"
APP="${1:-$(squid_get app "$(basename "$PWD")")}"
PROJECT="$(sec_project "$APP")"
die() { echo "$1" >&2; exit 1; }
[ -f docker-compose.yml ] || die "No docker-compose.yml here — run from the app root."
[ "$(sec_provider)" = infisical ] || die "This app uses $(sec_label) (.squid/config.yml secrets:). Moving it to Infisical is squidsecrets' job: squidsecrets migrate doppler->infisical."
for c in curl jq node openssl docker; do command -v "$c" >/dev/null || die "$c not found: brew install $c"; done

infisical_local_compose "$APP"
sec_runner_install
grep -qxF '.squid/local/' .gitignore 2>/dev/null || printf '\n# a local Infisical'"'"'s settings and logins — never committed\n.squid/local/\n' >> .gitignore
grep -qxF '.squid/local' .dockerignore 2>/dev/null || printf '.squid/local\n' >> .dockerignore
[ -n "$(npm pkg get scripts.secrets 2>/dev/null | tr -d '{}"[:space:]')" ] || npm pkg set scripts.secrets="node .squid/secrets.mjs run --"
infisical_local_up "$APP"
sec_config_ensure "$PROJECT" dev
have="$(sec_names "$PROJECT" dev)"
if ! printf '%s\n' "$have" | grep -qx POSTGRES_PASSWORD; then
  PW="$(openssl rand -hex 16)"
  sec_put_many "$PROJECT" dev POSTGRES_PASSWORD="$PW" DATABASE_URL="postgresql://postgres:$PW@db:5432/$APP"
  echo '{"event":"local_secrets_seeded","keys":"POSTGRES_PASSWORD DATABASE_URL"}'
  docker volume ls -q 2>/dev/null | grep -qx "$(basename "$PWD")_pgdata" \
    && echo "  ⚠ the app's Postgres volume already exists with another password: reset it (local data) with  docker compose down -v" >&2
fi
printf '%s\n' "$have" | grep -qx CORS_ORIGINS || sec_put "$PROJECT" dev CORS_ORIGINS "https://$APP.local"
infisical_local_dev_token "$PROJECT"
echo "Local Infisical ready: https://$APP-secrets.local (project $PROJECT-dev). Run: npm run secrets -- docker compose up"
