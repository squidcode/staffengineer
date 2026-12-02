# Multi-stage. Build context is the REPO ROOT (workspace deps live there).
# Production ships only compiled dist/ + backend prod deps. Prisma 7 emits a TS
# client into src/generated/prisma, so it compiles into dist — nothing to copy
# from node_modules.
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
COPY services/frontend/package.json services/frontend/
COPY services/backend/package.json services/backend/
RUN npm ci --ignore-scripts
COPY . .
RUN cd services/backend && npx prisma generate   # TS client → src/generated/prisma
RUN npm run build --workspace services/backend    # compiles app + client into dist

FROM node:22-alpine AS runner
WORKDIR /app
ENV NODE_ENV=production
# Secrets arrive at RUNTIME via the Doppler CLI — that's how the fleet delivers them
# (compose passes DOPPLER_TOKEN). Without this the container ACCEPTS DOPPLER_TOKEN and
# silently ignores it: no secrets, and the failure surfaces as an app-level error
# (e.g. Auth.js "MissingSecret") pointing at your config rather than at the image.
# ca-certificates: alpine ships a minimal store and doppler needs one for TLS.
RUN apk add --no-cache ca-certificates
COPY --from=dopplerhq/cli:3 /bin/doppler /usr/local/bin/doppler
COPY package.json package-lock.json ./
COPY services/backend/package.json services/backend/
RUN npm ci --omit=dev --ignore-scripts --workspace services/backend
COPY --from=build /app/services/backend/dist ./services/backend/dist
COPY --from=build /app/services/backend/newrelic.cjs ./services/backend/newrelic.cjs
COPY --from=build /app/services/backend/start.sh ./services/backend/start.sh
# With Infisical (secrets: infisical) start.sh / migrate.sh read secrets through this (plain node).
COPY --from=build /app/.squid/secrets.mjs ./.squid/secrets.mjs
# Migrations run from this same image (App Platform PRE_DEPLOY job `migrate`, command
# `sh services/backend/migrate.sh`): the prisma CLI + dotenv are runtime dependencies for
# that, and the schema, the migrations and the prisma config file ship with the image.
COPY --from=build /app/services/backend/prisma ./services/backend/prisma
COPY --from=build /app/services/backend/__PRISMA_CONFIG__ ./services/backend/__PRISMA_CONFIG__
COPY --from=build /app/services/backend/migrate.sh ./services/backend/migrate.sh
ENV NEW_RELIC_HOME=/app/services/backend
EXPOSE 3000
# start.sh preloads the New Relic agent (+ its ES-module loader) when a key is set.
CMD ["sh", "services/backend/start.sh"]
