# Multi-stage. Build context is the REPO ROOT (workspace deps live there).
# Production image ships only Next's standalone compiled output — no source, no dev deps.
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
COPY services/frontend/package.json services/frontend/
COPY services/backend/package.json services/backend/
RUN npm ci --ignore-scripts
COPY . .
# NEXT_PUBLIC_* are inlined into the bundle by `next build`, so they must exist NOW, not at
# runtime. CI writes them (Doppler prd → services/frontend/.env.production) before this
# build; the local prod compose passes NEXT_PUBLIC_API_URL as a build arg instead.
# Never `ENV` the arg: unset, it becomes an EMPTY variable, and Next lets a variable that is
# set (even to "") win over .env.production — the API URL would be baked in as "".
ARG NEXT_PUBLIC_API_URL
RUN [ -n "$NEXT_PUBLIC_API_URL" ] || unset NEXT_PUBLIC_API_URL; \
    npm run build --workspace services/frontend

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
COPY --from=build /app/services/frontend/.next/standalone ./
COPY --from=build /app/services/frontend/.next/static ./services/frontend/.next/static
COPY --from=build /app/services/frontend/public ./services/frontend/public
# With Infisical (secrets: infisical) the server starts through this instead (plain node).
COPY --from=build /app/.squid/secrets.mjs ./.squid/secrets.mjs
EXPOSE 3000
# Conditional so a local prod-compose run without a token still works.
CMD ["sh","-c","if [ -n \"$DOPPLER_TOKEN\" ]; then exec doppler run -- env -u DOPPLER_TOKEN node services/frontend/server.js; elif [ -n \"$INFISICAL_TOKEN\" ]; then exec node .squid/secrets.mjs run -- node services/frontend/server.js; else exec node services/frontend/server.js; fi"]
