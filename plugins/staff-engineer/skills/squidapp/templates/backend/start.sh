#!/bin/sh
# Backend entrypoint. Preload the New Relic agent BEFORE any app module, so it can
# instrument them: an in-app require()/import runs too late and misses instrumentation.
# The backend is an ES-module app ("type": "module"), which needs both halves:
#   -r newrelic                        starts the agent and instruments CommonJS packages
#   --import newrelic/esm-loader.mjs   instruments what is loaded through `import`; without
#                                      it an error thrown in a controller never reaches NR
# (docs.newrelic.com → Node.js agent → "ES modules"). The agent's config is newrelic.cjs:
# in an ES-module package a newrelic.js cannot be read and is skipped with only a warning.
# Dormant by design: plain `node` with no key.
# Re-exec under doppler when a token is present, so secrets are in the environment
# BEFORE the app (and the NR agent preload) start. No token = no-op. `env -u DOPPLER_TOKEN`:
# the app never holds the token itself (it could read every secret of the config), so a
# dependency, an error reporter or /proc/<pid>/environ cannot leak it.
if [ -n "$DOPPLER_TOKEN" ] && [ -z "$DOPPLER_WRAPPED" ]; then
  export DOPPLER_WRAPPED=1
  exec doppler run -- env -u DOPPLER_TOKEN sh "$0" "$@"
fi
# The same with Infisical (secrets: infisical): .squid/secrets.mjs reads the config INFISICAL_TOKEN
# names, then runs this script again without the token. No token = no-op.
if [ -n "$INFISICAL_TOKEN" ]; then
  exec node "$(dirname "$0")/../../.squid/secrets.mjs" run -- sh "$0" "$@"
fi

if [ -n "$NEW_RELIC_LICENSE_KEY" ]; then
  exec node --import newrelic/esm-loader.mjs -r newrelic services/backend/dist/main.js
else
  exec node services/backend/dist/main.js
fi
