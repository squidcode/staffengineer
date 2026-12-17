# Staff Engineer 🦑

[![staffengineer.dev](https://img.shields.io/badge/staffengineer.dev-site-0f766e)](https://staffengineer.dev/?utm_source=github&utm_medium=readme)
[![Claude Code plugin](https://img.shields.io/badge/Claude%20Code-plugin-d97706)](https://code.claude.com/docs/en/plugins)
[![Claude plugin directory](https://img.shields.io/badge/Claude-plugin%20directory-7c3aed)][claude-directory]
[![License: MIT](https://img.shields.io/badge/license-MIT-2563eb)](LICENSE)

[claude-directory]: https://claude.ai/customize/plugins/id/c76a9917-31a4-497a-81e9-58c6fb9ab64e%40anthropic-plugin-directory?via=directory

**Free Claude Code skills that assess an existing project or scaffold a production-shaped app on your computer, and a one-time paid pack that ships it to DigitalOcean.**

For developers using Claude Code on **macOS, Linux or Windows through WSL2** who run production on **DigitalOcean** (App Platform, Container Registry, managed Postgres, Spaces).

The site, with the full skill list and the $99 checkout: [staffengineer.dev](https://staffengineer.dev/?utm_source=github&utm_medium=readme).

## Demo

After installing the plugin, ask Claude Code to scaffold `orbit` in an empty directory using local Infisical. When the scaffold finishes, start the app and check the API from a second terminal.

```console
$ npm run local
$ curl -fsS https://orbit-api.localhost/health
{"status":"ok"}
```

Open the address printed by the launcher. These examples use Portless. With OrbStack the addresses end in `.local`.

## Release 0.21.0

Staff Engineer is in Claude's plugin directory. [Add it to Claude][claude-directory] for six read-only guides in Claude Code, Cowork and the Claude apps: review an existing project, check local prerequisites and plan a new app. The [GitHub marketplace plugin](https://github.com/squidcode/staffengineer#install) still includes the tools that create projects and manage updates. Install one edition at a time.

## Release 0.20.1

The Claude directory candidate offers six read-only guides. Use them to review a project, check local prerequisites or diagnose an edition mismatch. The [GitHub marketplace plugin](https://github.com/squidcode/staffengineer) still includes the tools that create projects and manage updates. Directory approval is separate.

## Release 0.20.0

Run your app on **macOS, Linux or Windows through WSL2**. Use Git, Node.js 24+, npm and Docker Compose with Linux containers. On Windows, run Claude Code and the tools inside your Ubuntu WSL2 distribution and keep the checkout in its Linux filesystem. Enable Docker Desktop integration for that distribution or run Docker Engine inside it.

We recommend OrbStack on Mac for its built-in HTTPS addresses. With other local Docker engines use [Portless](https://portless.sh/) (`npm install -g portless@0.19.0`). Run `npm run local` in a new project to start the stack and see the addresses. Use `npm run local -- down` to stop it without deleting data. Use a unique app name for each project. Browser trust is a separate, one-time decision. See the [HTTPS guide](https://portless.sh/https) for your browser and Windows host.

New pull request, staging and deployment workflows check the app on all three systems. Private repositories may use more GitHub Actions minutes. Updating skills leaves existing apps and workflows untouched.

## Release 0.19.2

The six-skill Claude directory candidate now includes the Staff Engineer icon and direct links to [help](https://github.com/squidcode/staffengineer/issues), [setup instructions](https://github.com/squidcode/staffengineer#directory-companion-tools), [privacy](https://staffengineer.dev/privacy) and [terms](https://staffengineer.dev/terms). Keep license keys and other secrets out of public issues.

## Release 0.19.1

The GitHub plugin keeps its six executable workflows. The [directory candidate](https://github.com/squidcode/staffengineer#directory-companion-tools) guides setup and private activation in a separate terminal. This release also rejects unexpected license destinations and redirects when accessing Infisical.

## New in 0.19.0

Already have an app? Run `/squidadopt` in the repository for a free, read-only compatibility report and migration plan. Use `/squidapp` in an empty directory for a new project. The [full pack](https://staffengineer.dev/skills) now has 24 skills including all six free ones. [Changelog](https://staffengineer.dev/changelog).

## Install

Pick one edition.

**Claude's plugin directory.** [Add Staff Engineer to Claude][claude-directory]. You get six read-only guides in Claude Code, Cowork and the Claude apps. Anthropic reviews each version and Claude keeps it up to date.

**GitHub marketplace, in Claude Code.** This edition includes the tools that create the project and manage updates:

```
/plugin marketplace add squidcode/staffengineer
/plugin install staff-engineer@staffengineer
```

Then talk to Claude. For example: *"scaffold a new app called orbit"* or *"check my devops toolchain"*.

## Six free skills

| Skill | What it does |
|-------|--------------|
| **squidapp** | Scaffold a local app: Next.js + NestJS/Prisma + Postgres, local HTTPS through Portless or OrbStack, secrets in Doppler or a local Infisical (`--secrets infisical`), never a committed `.env`, CORS allow-list + HSTS in production, husky pre-commit, parallel PR CI. Multi-stage prod Dockerfiles (the backend image can run its own migrations). |
| **squidadopt** | Inspect an existing repository locally, identify compatible skills and plan a migration. Requires Python 3.9+. |
| **squidops** | Devops toolchain doctor: checks Docker Compose, local HTTPS, git, gh, doctl, AWS CLI, gcloud, Doppler, New Relic CLI, Cloudflare wrangler and Resend are installed **and authenticated**; offers installs and explains how to log in. |
| **squidhelp** | List your installed squid skills, or show one in detail (`squidhelp <name>`). |
| **squidup** | Update the installed skills. With no license key it refreshes these free skills from this public repo. With a saved license key it downloads the paid pack (see below). |
| **squidupgrade** | Buy and install the paid pack: opens the pricing page, saves your license key, then downloads the pack. |

## Directory companion tools

The [Claude directory edition](directory/staff-engineer/README.md) is [listed in Claude's plugin directory][claude-directory]. It contains the same six workflows as written instructions. Claude handles its updates and helps review your results. The GitHub marketplace plugin includes the executable tools and remains the automatic setup option. Install one edition at a time.

For a separate terminal workflow, [download the tagged source](https://github.com/squidcode/staffengineer/releases) and inspect it first. Open Terminal at the extracted repository root. Keep this terminal open for the steps below.

```bash
tools="$PWD/plugins/staff-engineer/skills"
```

### New app

Start Docker and check the prerequisites with squidops. Pick an unused directory and a lowercase app name. This example installs dependencies and creates a local Infisical instance. For Doppler, use `--secrets doppler` with a signed-in account.

```bash
mkdir "$HOME/orbit" && cd "$HOME/orbit" && "$tools/squidapp/scaffold.sh" orbit --secrets infisical
```

Follow the startup instructions printed on success. Check that the frontend loads and the API health response reports ok at the printed addresses. Substitute your own app name for orbit. Never retry in a partially generated workspace.

### Activation and updates

License holders can use the separate terminal prompt. Enter the key only at the hidden prompt. Keep it out of chat and shell history.

```bash
SQUID_NO_OPEN=1 "$tools/squidupgrade/upgrade.sh"
```

The tool saves your license locally and downloads the full pack from Staff Engineer. After a successful install, restart Claude Code, confirm the full pack appears in squidhelp, and disable the duplicate free plugin. To update that separate installation, run `"$tools/squidup/update.sh"` in the same terminal. For the directory edition alone, check Claude’s plugin manager instead.

## Paid pack — 18 more skills, $99 once

The free skills get the app running on your machine. The paid pack adds the ship-it lifecycle: **18 skills**, **$99 once** (every later skill included), **14-day money-back**.

[Get the pack — $99](https://staffengineer.dev/pricing?utm_source=github&utm_medium=readme)

- **squidrollback** — redeploy a previous production build without reverting the database
- **squidoncall** — investigate incidents and recommend rollback or a fix
- **squidbackup** — Prove a PostgreSQL backup restores
- **squidauth** — Add Google sign-in and account sessions
- **squidpay** — Accept payments with Stripe or Polar
- **squidlaunch** — Check an app before going live
- **squidseo** — Make public pages easy to find and share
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

In Claude, run **`squidupgrade`** (or ask *"unlock the full squid pack"*). The license key arrives by email after checkout.

## What squidup and squidupgrade fetch

The updater and upgrader make the requests below when you run them. Scaffolding and toolchain checks also contact their package registries or configured providers when needed.

The license key from the purchase email is the only credential they send. They do not send a GitHub token, a cloud token, or any other secret.

For one run of `squidup`, the key is taken in this order:

1. `SQUID_LICENSE_KEY` in the environment. `squidup` uses it for that run and does not save it.
2. Otherwise the first line of `${XDG_CONFIG_HOME:-$HOME/.config}/staffengineer/license`. That file is created mode 600. When it holds a key it wins over the Keychain, because a Keychain save deletes the file.
3. Otherwise the macOS Keychain generic password whose account is the current user and whose service is `squidskills-license`, read with `security find-generic-password -w`.

If that Keychain item cannot be read (the Keychain is locked and the session cannot prompt), `squidup` stops and changes nothing. It does not treat the failure as "no license", and it does not replace a paid install with the free skills. Unlock the Keychain, or pass `SQUID_LICENSE_KEY` for that run.

`squidupgrade` is what saves a key. Pass it as `SQUID_LICENSE_KEY`. A positional argument still works, and it shows up in the process list, which is why the script tells you not to use one. When `security` works and the key has no spaces or control characters, the key is written to the Keychain through `security -i` (stdin, not an argument). Otherwise it is written to the mode-600 file above. `--forget` deletes the Keychain item and the file. When a key is already saved, `squidupgrade` runs `squidup` and does not ask again.

**No license key.** `squidup` does not contact staffengineer.dev. It runs `git clone --depth 1` of `SQUID_FREE_REPO`, default `https://github.com/squidcode/staffengineer.git`. The clone command passes no token. It stages `lib`, `squidops`, `squidapp`, `squidadopt`, `squidhelp`, `squidup`, and `squidupgrade`, then installs them together in `CLAUDE_SKILLS_DIR`, default `~/.claude/skills`. The update also removes the paid version marker so a later licensed update downloads the full pack again. A marketplace install of the free plugin can also refresh with `/plugin update`.

**With a license key.** The key goes out only as an `Authorization: Bearer` header. The header is written to a temp file created with mode 0600 and passed to `curl` as `-H @file`, so the key is not in the URL and not in the process list. User-Agent is `squidup`. Accept is `application/json, application/zip`. The base URL is `SQUID_PACK_URL`, default `https://staffengineer.dev/api/pack` (a trailing slash is removed).

1. `GET https://staffengineer.dev/api/pack/latest` (30 second timeout). The JSON must include `version` and `sha256` (64 hex digits). If `~/.claude/skills/.staff-engineer-version` is already that version, it stops, unless you passed `--force`.
2. Otherwise `GET https://staffengineer.dev/api/pack/download?version=<version>` (300 second timeout). The body is a zip of skill directories. Its sha256 must match step 1, and the `VERSION` file inside the zip must equal `version`. Only then are those directories and the version marker installed together in `~/.claude/skills`. If an update is interrupted, the next run restores any unfinished install before checking for updates.

A rejected key (HTTP 401 `missing_license` or HTTP 403 `invalid_license`) exits 3 and leaves the installed skills as they were. No response, or HTTP 503, exits 4 and leaves them unchanged. Any other failure leaves them unchanged.

`squidupgrade` with no key saved does not download. It prints what the paid pack adds and opens `SQUID_SHOP_URL` (default [https://staffengineer.dev/pricing](https://staffengineer.dev/pricing?utm_source=github&utm_medium=readme)) with `open` or `xdg-open`, unless `SQUID_NO_OPEN=1`. On a terminal it can read a key without echoing it, then save and install. Without a terminal it exits without installing.

`SQUID_FREE_REPO`, `SQUID_PACK_URL`, and `SQUID_SHOP_URL` are overrides on the machine running the script. The license endpoint accepts only the Staff Engineer pack service or an explicit loopback test server at 127.0.0.1 with the same API path. Do not set overrides in an untrusted workspace.

When the free skills came from this marketplace, the paid zip is installed in `~/.claude/skills` beside the plugin. Remove the `staff-engineer` plugin afterwards (`/plugin`) so the free skills are not listed twice.

## License

MIT — see [LICENSE](LICENSE).
