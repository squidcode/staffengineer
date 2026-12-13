---
name: squidupgrade
description: Upgrade from the free Staff Engineer skills to the full paid squidcode pack (squidinfra, squidci, squidstage, squidfeature, squiddomain, squidsecrets, squidmon, squidpush, squidflow, squidmail, squidstore, squidrollback, squidoncall, squidbackup, squidauth, squidpay, squidseo, squidlaunch). Shows where to buy it, saves the license key (macOS Keychain, or a private file where there is no Keychain) and installs the full set; if already licensed, upgrades to the latest. Use when the user says "squidupgrade", "buy the full pack", "unlock the paid skills", "upgrade squid", gives you a Staff Engineer license key, or asks for deploy/infra/monitoring/CI skills they don't have yet.
---

# squidupgrade

Move from the free tier to the full paid pack. The script takes the license key from the environment (`SQUID_LICENSE_KEY`) and only asks for it on a terminal, so you can run every step yourself.

```bash
"${CLAUDE_SKILL_DIR}/upgrade.sh"                    # no key yet, or already licensed
SQUID_LICENSE_KEY='<license-key>' "${CLAUDE_SKILL_DIR}/upgrade.sh"   # save the key, install the full pack
"${CLAUDE_SKILL_DIR}/upgrade.sh" --forget           # remove the saved key
```

1. **Run it with no arguments.** If a license is already saved, it upgrades to the latest full pack (same as a paid `squidup`) and you are done. Otherwise it prints what the pack adds and opens https://staffengineer.dev/pricing in the user's browser.
2. **Ask the user for the license key.** It is in their purchase email. The pack is a one-time purchase.
3. **Run it again with the key** in `SQUID_LICENSE_KEY`, not as an argument: arguments show up in the process list. It saves the key (macOS Keychain, or `~/.config/staffengineer/license` with mode 600 where there is no Keychain), then downloads, verifies and installs the full pack.
4. Tell the user to restart Claude Code (or `/reload`).

Don't repeat the key back to the user and don't write it anywhere yourself: the script stores it.

If it fails, nothing is installed and the message says why:

- **Exit 3, the key was rejected.** The user checks it against the purchase email; run step 3 again with the right key. Help: https://staffengineer.dev/pricing
- **Exit 4, the download service is not reachable right now.** The key stays saved, so running `squidup` later finishes the install.

If the free skills came from the plugin marketplace, the full pack is installed in `~/.claude/skills/` beside them. Remove the `staff-engineer` plugin afterwards (`/plugin`) so the free skills are not listed twice.

**The full pack adds:** `squidinfra` (DigitalOcean infra), `squidci` (GitHub CI/CD), `squidstage` (staging + promote), `squidfeature` (per-PR previews), `squiddomain` (custom domain), `squidsecrets` (self-hosted secrets), `squidmon` (New Relic), `squidpush` (real-time: Soketi locally, Pusher.com in production), `squidflow` (durable workflows / Inngest), `squidmail` (transactional email), `squidstore` (file uploads).

Also included are `squidrollback`, `squidoncall`, `squidbackup`, `squidauth`, `squidpay`, `squidseo` and `squidlaunch`.
