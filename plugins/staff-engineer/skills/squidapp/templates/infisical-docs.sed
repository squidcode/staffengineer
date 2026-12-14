# squidapp --secrets infisical: the README / CLAUDE.md / compose comments for an app whose dev
# secrets live in its local Infisical. Applied before the __PLACEHOLDER__ substitution.
s/Docker Compose + Doppler/Docker Compose + a local Infisical/
s/doppler run -- /npm run secrets -- /g
s/come from Doppler/come from the local Infisical/
s/is set in Doppler/is set in Infisical/
s/^## Secrets — Doppler only$/## Secrets — Infisical (local, self-hosted)/
s/^Secrets live in Doppler, \*\*never\*\* in a committed `\.env`\.$/Secrets live in this app's local Infisical (compose service `secrets`, https:\/\/__APP_NAME__-secrets.local), **never** in a committed `.env`./
s/^- Doppler project: .*$/- Infisical project: **`__DOPPLER_PROJECT__-dev`**; its settings and logins (UI: `INFISICAL_ADMIN_EMAIL` \/ `INFISICAL_ADMIN_PASSWORD`) are in `.squid\/local\/` (gitignored, local only)./
s/^- Add a secret: .*$/- Add a secret in the UI, then restart the stack. A fresh clone has no local Infisical yet: run squidapp's `local-secrets.sh` once (new dev values, nothing is shared)./
s/^Secrets stay in Doppler (`prd` config)/Secrets stay in Infisical (`prd`, on your self-hosted production Infisical: squidsecrets)/
s/^In Doppler only (project `__DOPPLER_PROJECT__`, config `dev`) — never a committed$/In the local Infisical only (project `__DOPPLER_PROJECT__-dev`, https:\/\/__APP_NAME__-secrets.local) — never a committed/
