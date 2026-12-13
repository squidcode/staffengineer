---
name: squidupgrade
description: Upgrade from the free Staff Engineer skills to the full paid squidcode pack (squidinfra, squidci, squidstage, squidfeature, squiddomain, squidsecrets, squidmon, squidpush, squidflow, squidmail, squidstore, squidrollback, squidoncall, squidbackup, squidauth, squidpay, squidseo, squidlaunch). Shows where to buy it, saves the license key (macOS Keychain, or a private file where there is no Keychain) and installs the full set; if already licensed, upgrades to the latest. Use when the user says "squidupgrade", "buy the full pack", "unlock the paid skills", "upgrade squid", or asks for deploy/infra/monitoring/CI skills they don't have yet.
---

# squidupgrade

Use this executable only for the GitHub or standalone installation. The directory edition has its own instructions. Keep the key out of chat, saved command history and process arguments. Never ask a user to send a key in a message. If a key appears in chat do not echo it or re-use it.

1. For an existing saved license, run the updater through the bundled upgrade tool. Without a saved key it explains the pack and opens the pricing page. For help only use the help flag.
2. For first activation, provide the absolute path of the bundled upgrade tool for the owner to run in their own terminal. It accepts a hidden prompt there. The owner can also supply SQUID_LICENSE_KEY privately in their own environment. The script saves the key to macOS Keychain or a private file and installs the full pack.
3. Restart Claude Code and verify the full pack with squidhelp.

```bash
"${CLAUDE_SKILL_DIR}/upgrade.sh" --help
"${CLAUDE_SKILL_DIR}/upgrade.sh"
"${CLAUDE_SKILL_DIR}/upgrade.sh" --forget
```

Use the last command only when asked to remove the saved key.

If it fails, nothing is installed and the message says why:

- **Exit 3, the key was rejected.** The user checks it against the purchase email; run step 3 again with the right key. Help: https://staffengineer.dev/pricing
- **Exit 4, the download service is not reachable right now.** The key stays saved, so running `squidup` later finishes the install.

If the free skills came from the plugin marketplace, the full pack is installed in `~/.claude/skills/` beside them. Remove the `staff-engineer` plugin afterwards (`/plugin`) so the free skills are not listed twice.

**The full pack adds:** `squidinfra` (DigitalOcean infra), `squidci` (GitHub CI/CD), `squidstage` (staging + promote), `squidfeature` (per-PR previews), `squiddomain` (custom domain), `squidsecrets` (self-hosted secrets), `squidmon` (New Relic), `squidpush` (real-time: Soketi locally, Pusher.com in production), `squidflow` (durable workflows / Inngest), `squidmail` (transactional email), `squidstore` (file uploads).

Also included are `squidrollback`, `squidoncall`, `squidbackup`, `squidauth`, `squidpay`, `squidseo` and `squidlaunch`.
