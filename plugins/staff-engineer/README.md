# staff-engineer

Free [Claude Code](https://code.claude.com) skills to take an app live on DigitalOcean. This plugin assesses existing repositories, scaffolds a local Next.js + NestJS/Prisma + Postgres app, checks that the devops toolchain is installed and signed in, lists the squid skills you have, updates them, and — only when you give it a license key — downloads the paid pack from staffengineer.dev.

It is built for **macOS, Linux and Windows through WSL2** and **DigitalOcean** production (App Platform, Container Registry, managed Postgres, Spaces). The site, the skill list, and the $99 checkout are at [staffengineer.dev](https://staffengineer.dev/?utm_source=github&utm_medium=readme).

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

In Claude Code:

```
/plugin marketplace add squidcode/staffengineer
/plugin install staff-engineer@staffengineer
```

This is the edition with the tools that create projects and manage updates. The read-only edition is [in Claude's plugin directory][claude-directory]. Install one edition at a time.

[claude-directory]: https://claude.ai/customize/plugins/id/c76a9917-31a4-497a-81e9-58c6fb9ab64e%40anthropic-plugin-directory?via=directory

## Skills in this plugin

| Skill | What it does |
|-------|--------------|
| **squidapp** | Scaffold the local app: Next.js + NestJS/Prisma + Postgres, Portless or OrbStack domains, Doppler or local Infisical, no committed `.env`. |
| **squidadopt** | Inspect an existing repository locally, identify compatible skills and plan a migration. Requires Python 3.9+. |
| **squidops** | Check Docker Compose, local HTTPS, git, gh, doctl, AWS CLI, gcloud, Doppler, New Relic CLI, Cloudflare wrangler, and Resend are installed and authenticated. |
| **squidhelp** | List installed squid skills, or show one (`squidhelp <name>`). |
| **squidup** | Update. With no license key, refresh these free skills from this public repo. With a key, download the paid pack. |
| **squidupgrade** | Save a license key and install the paid pack. With no key, open the pricing page and download nothing. |

The paid pack is 18 more skills (squidinfra, squidci, squidstage, squidfeature, squiddomain, squidsecrets, squidmon, squidpush, squidflow, squidmail, squidstore, squidrollback, squidoncall, squidbackup, squidauth, squidpay, squidseo, squidlaunch), **$99 once**, **14-day money-back**: [staffengineer.dev/pricing](https://staffengineer.dev/pricing?utm_source=github&utm_medium=readme).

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

MIT.
