#!/usr/bin/env bash
set -euo pipefail

# Scaffolds INTO the current directory. App name defaults to the folder name.
# usage: scaffold.sh [app-name] [doppler-project]

# --- pinned upstream majors: the ONE place to bump them ---------------------------------
# This script depends on these tools' CLI flags, on the layout of the files they generate
# and on the APIs the templates are written against. So it never follows a registry's
# `latest` tag: that tag moves without notice and can even point at a pre-release. (It
# did: prisma's `latest` became an 8.0.0 release candidate that rejects
# `prisma init --datasource-provider`, and every scaffold stopped halfway.)
# Each value is an npm MAJOR; the newest release within it is installed. Bump one on
# purpose, then scaffold a fresh app and check its lint / typecheck / build, its stack and
# its production backend image — in the skills' source repo: tests/scaffold.e2e.sh.
NEXT_MAJOR=16          # create-next-app, which writes the matching `next` into the app
NEST_CLI_MAJOR=12      # @nestjs/cli: `nest new` generates the NestJS 12 ES-module backend
PRISMA_MAJOR=7         # prisma CLI + @prisma/client — always the same major for both
NEWRELIC_MAJOR=14      # Node agent: start.sh preloads it, newrelic.cjs configures it
NESTJS_PINO_MAJOR=5    # LoggerModule / Logger as used by main.ts and app.module.ts
PINO_HTTP_MAJOR=11     # peer of nestjs-pino 5
DOTENV_MAJOR=18        # imported by the prisma config file that `prisma init` writes
HUSKY_MAJOR=9          # `husky init` + the .husky/pre-commit layout   (root package.json)
PRETTIER_MAJOR=3       # format / format:check                          (root package.json)
# Container images are pinned in the templates: node:22-alpine, postgres:16. Node and the
# New Relic agent move together: newrelic 14.13 aborts at startup on Node 24.16–24.18
# ("Assertion failed: (next_channel_index_) < (kMaxChannels)"), 22 and 24.12 are fine.

APP="${1:-$(basename "$PWD")}"
DIR="$(cd "$(dirname "$0")" && pwd -P)"   # -P resolves the install symlink so ../lib is reachable
. "$DIR/../lib/squid.sh"

# --- every step is named; a failure says WHICH step, never just an exit code ------------
STEP="preflight"; WROTE=""
step() { STEP="$1"; printf '\n==> %s\n' "$1"; }
die()  { echo "✗ $1" >&2; exit 1; }
# expect <what produced them> <path>... — a pinned tool stopped producing a file the next
# steps build on. Stop here rather than fail later somewhere unrelated.
expect() {
  local by="$1" f; shift
  for f in "$@"; do
    [ -e "$f" ] || die "$by did not create $f — its output layout changed; adjust scaffold.sh."
  done
}
on_exit() {
  local rc=$?
  [ "$rc" -eq 0 ] && return 0
  echo >&2
  echo "✗ scaffold.sh FAILED in step: $STEP (exit $rc)" >&2
  [ -z "$WROTE" ] || echo "  $(pwd) holds a half-built app. Fix the cause above, then re-run in a new, empty directory." >&2
}
trap on_exit EXIT

# Safety: this writes INTO $PWD (and would overwrite a CLAUDE.md/README.md/package.json
# already here). Refuse unless the directory is empty, so running it from the wrong
# place — an existing project, or an umbrella folder of projects — can't clobber files.
# A few benign dotfiles are allowed (a freshly `git init`ed or direnv'd dir still passes).
if [ -n "$(find . -mindepth 1 -maxdepth 1 ! -name .git ! -name .envrc ! -name .DS_Store ! -name .idea ! -name .vscode 2>/dev/null | head -1)" ]; then
  echo "Refusing to scaffold: $(pwd) is not empty." >&2
  echo "Run from an empty app dir, e.g.:  mkdir -p ~/dev/$APP && cd \"\$_\" && $(basename "$0") $APP" >&2
  exit 1
fi

# --- preflight: required tooling (Doppler, OrbStack) + optional (New Relic CLI) ---
offer_install() {  # $1 name, $2 install cmd; returns nonzero if declined
  [ -t 0 ] || return 1   # no terminal (an agent's shell): a prompt would read empty — don't ask
  printf 'Install %s now? [y/N]: ' "$1" >&2
  read -r ans
  case "$ans" in y|Y) eval "$2" ;; *) return 1 ;; esac
}

# Doppler — REQUIRED. Holds this app's secrets (no committed .env); every run is
# `doppler run -- …`. Free account at https://dashboard.doppler.com.
if ! command -v doppler >/dev/null 2>&1; then
  echo "Doppler CLI not found — it stores secrets and injects them at runtime." >&2
  offer_install "Doppler" "brew install dopplerhq/cli/doppler" || \
    { echo "Install it, sign up at dashboard.doppler.com, then re-run." >&2; exit 1; }
fi
if ! doppler me >/dev/null 2>&1; then
  echo "Doppler not logged in. Run 'doppler login' (browser auth), then re-run." >&2
  exit 1
fi

# OrbStack — REQUIRED. Provides the automatic *.local HTTPS domains (no host
# ports, no /etc/hosts). It's a fast, lightweight Docker/Linux runtime for macOS:
# far less CPU/RAM and quicker startup than Docker Desktop, with built-in local
# domains + TLS — which this compose setup depends on.
if [ "$(docker context show 2>/dev/null)" != "orbstack" ]; then
  echo "OrbStack isn't your active Docker provider (this stack needs its *.local domains)." >&2
  if command -v orb >/dev/null 2>&1 || [ -d /Applications/OrbStack.app ]; then
    echo "OrbStack is installed — start it ('open -a OrbStack'), then re-run." >&2
  else
    offer_install "OrbStack" "brew install --cask orbstack" || echo "Install it: brew install --cask orbstack" >&2
  fi
  echo "Then re-run." >&2; exit 1
fi

# New Relic CLI — OPTIONAL. APM + log monitoring. The backend ships the agent but
# stays dormant until NEW_RELIC_LICENSE_KEY is set, so this is non-blocking. Free
# account: https://newrelic.com/signup — add the license key to Doppler to turn on.
if ! command -v newrelic >/dev/null 2>&1; then
  echo "(Optional) New Relic CLI not found — APM/log monitoring stays off until you add a key." >&2
  offer_install "New Relic CLI" "brew install newrelic-cli" || true
fi

# --- resolve the Doppler project up front (before scaffolding anything) ---
# 2nd arg = use this name as-is (reuse if it exists). Otherwise default to $APP
# and, on a name collision, ask what to do.
STEP="resolve the Doppler project"
DOPPLER_PROJECT="${2:-$APP}"
if [ "$#" -lt 2 ]; then
  while doppler projects get "$DOPPLER_PROJECT" >/dev/null 2>&1; do
    if [ ! -t 0 ]; then   # no terminal to ask on: the caller decides, via the 2nd argument
      echo "Doppler project \"$DOPPLER_PROJECT\" already exists. Re-run with the project as the 2nd argument:" >&2
      echo "  $(basename "$0") $APP $DOPPLER_PROJECT     # reuse it" >&2
      echo "  $(basename "$0") $APP <another-name>     # or use a different project" >&2
      exit 1
    fi
    printf 'Doppler project "%s" already exists.\n  1) use existing  2) stop  3) enter a new name\nchoice [1/2/3]: ' "$DOPPLER_PROJECT" >&2
    read -r c
    case "$c" in
      1) break ;;
      2) echo "aborted." >&2; exit 1 ;;
      3) printf 'new doppler project name: ' >&2; read -r DOPPLER_PROJECT ;;
      *) echo 'pick 1, 2, or 3.' >&2 ;;
    esac
  done
fi

WROTE=1   # from here on a failure leaves files behind
step "git init"
mkdir -p services   # create-next-app needs the parent dir to exist
# Init a repo here unless THIS dir is already a repo root. (rev-parse walks up to
# a parent repo, so compare its toplevel to $PWD — otherwise we'd skip the init
# when scaffolding inside an outer repo and leave the app without its own .git.)
if [ "$(git rev-parse --show-toplevel 2>/dev/null)" != "$(pwd -P)" ]; then
  git -c init.templateDir= init -q   # empty templateDir avoids a "templates not found" warning
fi

# --- services (skip install + git; root workspace install handles deps once) ---
step "frontend: create-next-app@$NEXT_MAJOR"
npx --yes "create-next-app@$NEXT_MAJOR" services/frontend \
  --ts --eslint --app --src-dir --tailwind --import-alias "@/*" --use-npm --skip-install --disable-git --yes
expect "create-next-app@$NEXT_MAJOR" services/frontend/package.json services/frontend/tsconfig.json services/frontend/src/app

step "backend: nest new (@nestjs/cli@$NEST_CLI_MAJOR)"
npx --yes "@nestjs/cli@$NEST_CLI_MAJOR" new services/backend --package-manager npm --skip-install --skip-git
expect "nest new (@nestjs/cli@$NEST_CLI_MAJOR)" services/backend/package.json services/backend/tsconfig.build.json \
  services/backend/src/main.ts services/backend/src/app.module.ts \
  services/backend/src/app.controller.ts services/backend/src/app.service.ts
# The backend templates, start.sh and newrelic.cjs below are written for what this major
# generates: an ES-module package.
squid_esm services/backend \
  || die "nest new (@nestjs/cli@$NEST_CLI_MAJOR) did not generate an ES-module backend (\"type\": \"module\") — adjust start.sh / newrelic.cjs handling in scaffold.sh."

# --- root files from templates ---
step "root files from templates"
sed -e "s/__APP_NAME__/$APP/g" -e "s/__HUSKY_MAJOR__/$HUSKY_MAJOR/g" -e "s/__PRETTIER_MAJOR__/$PRETTIER_MAJOR/g" \
  "$DIR/templates/package.json" > package.json
for f in docker-compose.yml docker-compose.prod.yml; do
  sed "s/__APP_NAME__/$APP/g" "$DIR/templates/$f" > "$f"
done
for f in README.md CLAUDE.md; do
  sed -e "s/__APP_NAME__/$APP/g" -e "s/__DOPPLER_PROJECT__/$DOPPLER_PROJECT/g" \
    "$DIR/templates/$f" > "$f"
done
mkdir -p .github/workflows .husky
cp "$DIR/templates/ci.yml" .github/workflows/ci.yml
cp "$DIR/templates/gitignore" .gitignore
cp "$DIR/templates/prettierignore" .prettierignore
cp "$DIR/templates/dockerignore" .dockerignore

# production: multi-stage Dockerfiles (compiled output only) + Next standalone output
step "service files from templates"
cp "$DIR/templates/frontend.Dockerfile" services/frontend/Dockerfile
cp "$DIR/templates/backend.Dockerfile" services/backend/Dockerfile
rm -f services/frontend/next.config.*
# allowedDevOrigins = the app's OrbStack domain: `next dev` blocks hot reload from any other origin.
sed "s/__APP_NAME__/$APP/g" "$DIR/templates/next.config.ts" > services/frontend/next.config.ts

# backend: New Relic APM + pino log forwarding (dormant without NEW_RELIC_LICENSE_KEY).
# The agent is preloaded by start.sh (`node --import newrelic/esm-loader.mjs -r newrelic`),
# never imported in the app. Its config is newrelic.cjs — the agent require()s it, which
# an ES-module package only allows for a .cjs file.
# squid_cp_ts: in an ES-module backend, relative imports need the `.js` suffix.
# health.controller.ts = GET /health, the liveness route squidmon's synthetic check pings
# (<app-url>/api/health in production: App Platform routes /api to the backend, prefix stripped).
for f in main.ts http-security.ts app.module.ts health.controller.ts; do
  squid_cp_ts "$DIR/templates/backend/$f" "services/backend/src/$f" services/backend
done
cp "$DIR/templates/backend/start.sh"      services/backend/start.sh
cp "$DIR/templates/backend/migrate.sh"    services/backend/migrate.sh   # the production PRE_DEPLOY job
chmod +x services/backend/start.sh services/backend/migrate.sh
sed "s/__APP_NAME__/$APP/g" "$DIR/templates/backend/newrelic.cjs" > services/backend/newrelic.cjs

# Uniform typecheck script in each service (Next/Nest don't add one). The frontend's needs
# `next typegen` first: the generated app uses route types (LayoutProps, …) that live in
# .next/types, which is git-ignored — without it tsc fails on every fresh checkout, CI included.
npm pkg set scripts.typecheck="tsc --noEmit" -w services/backend
npm pkg set scripts.typecheck="next typegen && tsc --noEmit" -w services/frontend

# --- Doppler: secrets live here, NEVER in a committed .env ---
step "Doppler: project $DOPPLER_PROJECT + dev secrets"
PW="$(openssl rand -hex 16)"
doppler projects create "$DOPPLER_PROJECT" >/dev/null 2>&1 || true   # no-op if reusing
doppler setup -p "$DOPPLER_PROJECT" -c dev --no-interactive
doppler secrets set \
  POSTGRES_PASSWORD="$PW" \
  DATABASE_URL="postgresql://postgres:$PW@db:5432/$APP" \
  CORS_ORIGINS="https://$APP.local" \
  -p "$DOPPLER_PROJECT" -c dev >/dev/null

# backend: Prisma + New Relic + pino
step "npm install (workspaces)"
npm install                                  # workspace install (also pulls husky/prettier)
step "backend: runtime dependencies (@prisma/client@$PRISMA_MAJOR, prisma@$PRISMA_MAJOR, dotenv@$DOTENV_MAJOR, newrelic@$NEWRELIC_MAJOR, nestjs-pino@$NESTJS_PINO_MAJOR)"
# prisma (the CLI) and dotenv (imported by the prisma config file) are RUNTIME dependencies:
# the production image runs `prisma migrate deploy` itself (migrate.sh, App Platform's
# PRE_DEPLOY job), and `npm ci --omit=dev` would leave both out.
npm i "@prisma/client@$PRISMA_MAJOR" "prisma@$PRISMA_MAJOR" "dotenv@$DOTENV_MAJOR" "newrelic@$NEWRELIC_MAJOR" \
  "nestjs-pino@$NESTJS_PINO_MAJOR" "pino-http@$PINO_HTTP_MAJOR" -w services/backend

step "backend: prisma init (prisma@$PRISMA_MAJOR)"
# `npx --no`: run the CLI installed above, never fetch whatever the registry calls latest.
# --output: Prisma emits a TS client — put it INTO src/ so `nest build` compiles it into
#   dist (prod runs only compiled output, no node_modules/.prisma).
# --no-skills: `prisma init` otherwise downloads agent-skill files from GitHub into the
#   backend (.claude/, .agents/, .windsurf/, skills-lock.json): unpinned content in the
#   app's first commit, and one more network dependency for the scaffold.
( cd services/backend && npx --no -- prisma init --datasource-provider postgresql \
    --output ../src/generated/prisma --no-skills )
expect "prisma init" services/backend/prisma/schema.prisma
grep -Eq 'output[[:space:]]*=[[:space:]]*"\.\./src/generated/prisma"' services/backend/prisma/schema.prisma \
  || die "prisma init ignored --output: prisma/schema.prisma does not emit the client into src/generated/prisma."
# The config file's name depends on the release (prisma.config.ts, prisma7.config.ts).
PRISMA_CONFIG=""
for f in "prisma.config.ts" "prisma$PRISMA_MAJOR.config.ts"; do
  [ -f "services/backend/$f" ] && PRISMA_CONFIG="$f"
done
[ -n "$PRISMA_CONFIG" ] || die "prisma init wrote no prisma config file (looked for prisma.config.ts, prisma$PRISMA_MAJOR.config.ts)."
rm -f services/backend/.env services/backend/prisma/.env  # DATABASE_URL comes from Doppler, not a file
# The production image ships the config file (migrate.sh runs the CLI there): name it in the Dockerfile.
sed "s/__PRISMA_CONFIG__/$PRISMA_CONFIG/g" services/backend/Dockerfile > services/backend/Dockerfile.new \
  && mv services/backend/Dockerfile.new services/backend/Dockerfile
# Keep the prisma config (backend root, outside src) out of the app build, so tsc's
# rootDir stays = src and compiled output lands at dist/main.js (not dist/src/main.js).
PRISMA_CONFIG="$PRISMA_CONFIG" node -e 'const fs=require("fs"),f="services/backend/tsconfig.build.json";const j=JSON.parse(fs.readFileSync(f,"utf8"));j.exclude=[...new Set([...(j.exclude||[]),process.env.PRISMA_CONFIG])];fs.writeFileSync(f,JSON.stringify(j,null,2)+"\n")'

# husky pre-commit (after install so the binary exists; overwrite husky's sample)
step "husky: pre-commit hook (husky@$HUSKY_MAJOR)"
npx --no -- husky init
cp "$DIR/templates/pre-commit" .husky/pre-commit
chmod +x .husky/pre-commit
[ "$(git config core.hooksPath)" = ".husky/_" ] \
  || die "husky did not point git at .husky/_ (core.hooksPath) — the pre-commit hook would never run."

# .squid manifest — the app's choices; every squid skill reads it (missing key = default).
step ".squid/config.yml"
squid_init
squid_default app "$APP"
squid_default secrets doppler          # doppler | dotenv (dotenv = tracked follow-up)
squid_default monitoring newrelic      # newrelic | none
squid_default realtime none            # pusher | none
squid_default workflows none           # inngest | none
squid_default dopplerProject "$DOPPLER_PROJECT"
[ "$(squid_get secrets doppler)" = dotenv ] && \
  echo "note: .squid secrets=dotenv isn't honored yet — scaffolded with Doppler." >&2

# Normalize generated files. `prisma init` and nest emit their config files in a style
# prettier rejects, so a freshly scaffolded app failed its OWN format:check (and therefore
# its pre-commit hook) on commit #1. Not optional: a failure here is a failure of that hook.
step "prettier: normalize generated files"
npx --no -- prettier --write "services/**/*.{ts,tsx,js,jsx,json}" >/dev/null

echo
echo "Scaffolded $APP (Doppler project: $DOPPLER_PROJECT). Next:"
echo "  doppler run -- docker compose up"
echo "  FE  https://$APP.local"
echo "  API https://$APP-api.local   (health: /health)"
echo "  migrate: doppler run -- docker compose exec -w /app/services/backend backend npx prisma migrate dev"
