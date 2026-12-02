# Staff Engineer 🦑

**Free [Claude Code](https://code.claude.com) skills that give Claude staff-engineer instincts for shipping real apps.**

A small, opinionated toolkit: scaffold a production-shaped full-stack app in seconds, and keep your dev machine's toolchain honest — all with best practices baked in (Docker, Doppler or Infisical secrets, OrbStack domains, pre-commit checks, parallel CI).

## Install (Claude Code marketplace)

```
/plugin marketplace add squidcode/staffengineer
/plugin install staff-engineer@staffengineer
```

Then just talk to Claude — e.g. *"scaffold a new app called orbit"* or *"check my devops toolchain"*.

## What's included (free)

| Skill | What it does |
|-------|--------------|
| **squidapp** | Scaffold a local app: Next.js + NestJS/Prisma + Postgres, OrbStack magic domains, secrets in Doppler or a local Infisical (`--secrets infisical`), never a committed `.env`, CORS allow-list + HSTS in production, husky pre-commit, parallel PR CI. Multi-stage prod Dockerfiles (the backend image can run its own migrations). |
| **squidops** | Devops toolchain doctor: checks brew, git, gh, doctl, AWS CLI, gcloud, Doppler, New Relic CLI, Cloudflare wrangler and Resend are installed **and authenticated**; offers installs and explains how to log in. |
| **squidhelp** | List your installed squid skills, or show one in detail (`squidhelp <name>`). |
| **squidup** | Update your installed squid skills to the latest. |
| **squidupgrade** | Unlock the full pack (deploy + monitoring + more). |

## Upgrade to the full pack

The paid pack adds the whole ship-it lifecycle:

- **squidinfra** — DigitalOcean infra (container registry, App Platform, managed Postgres, migrations before every deploy)
- **squidci** — GitHub Actions CI/CD (checks + migrations → build amd64 → push DOCR → deploy → health check)
- **squidstage** — a staging environment fed by a `staging` branch, and a promote that ships the exact staging image to production
- **squidfeature** — a preview app per pull request, removed when the PR closes
- **squiddomain** — a custom domain end to end (Cloudflare DNS, certificate, app URLs)
- **squidsecrets** — self-hosted secrets (Infisical on your DigitalOcean account), and a migration from Doppler and back
- **squidmon** — New Relic (APM, Browser, logs, dashboard, alerts, deployment markers)
- **squidpush** — real-time messaging (Pusher protocol: Soketi locally, Pusher.com in production)
- **squidflow** — durable workflows / background jobs (Inngest)
- **squidmail** — transactional email (Resend or Sepiasend in production, Mailpit locally)
- **squidstore** — file uploads (DigitalOcean Spaces in production, MinIO locally)

Run **`squidupgrade`** in Claude (or just ask *"unlock the full squid pack"*).

## License

MIT — see [LICENSE](LICENSE).
