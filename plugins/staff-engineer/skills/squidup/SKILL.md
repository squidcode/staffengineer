---
name: squidup
description: Update the installed squidcode ("squid") skills to the latest version. With no license it refreshes the free Staff Engineer skills from the public repo; with a saved license key it downloads the full paid pack, verifies it and swaps it in. Use when the user says "squidup", "update squid skills", "update my skills", or "get the latest squid skills".
---

# squidup

Only use the official Staff Engineer pack endpoint. Loopback overrides are for isolated test fixtures. For the separate Claude directory edition, use Claude’s native plugin controls.

Updates your installed squid skills in place. It never prompts, so run it directly:

```bash
"${CLAUDE_SKILL_DIR}/update.sh"            # update
"${CLAUDE_SKILL_DIR}/update.sh" --force    # reinstall the full pack even if it is current
```

- **No license saved** → refreshes the **free** skills (squidops, squidapp, squidadopt, squidhelp, squidup, squidupgrade) from `github.com/squidcode/staffengineer`.
- **License saved** (by `squidupgrade`, in the macOS Keychain or in `~/.config/staffengineer/license` where there is no Keychain) → asks `staffengineer.dev` for the latest **full** pack. If it is already installed, it says so and stops. If there is a newer one, it downloads the zip, checks its sha256, and only then replaces the skill directories: all of them, or none.
- **A saved license that cannot be read** (the Keychain is locked, or the session may not ask for it) is an error, not "no license": the script stops and changes nothing, so a full install is never overwritten by the free skills. Unlock the Keychain, or set `SQUID_LICENSE_KEY` for the run.
- **One update installs at a time.** A second run started meanwhile waits for the first (up to a minute), then installs. If a run was killed halfway, the next run first puts back the skills it had replaced and says so.

Read the output and tell the user what happened:

| Exit | Meaning | What to do |
|---|---|---|
| 0 | Updated, or already up to date | After an update, tell the user to restart Claude Code (or `/reload`). |
| 3 | The license key was rejected | Nothing was changed. The user checks the key against their purchase email and you save the right one with `squidupgrade` (`SQUID_LICENSE_KEY=<key> upgrade.sh`). Help: https://staffengineer.dev/pricing |
| 4 | The download service could not be reached, or is not ready | Nothing was changed. Try again later. |
| other | Something else failed; the message says what | Nothing was changed. |

To use a key for one run without saving it, set `SQUID_LICENSE_KEY`. Marketplace users on the free tier can also just run `/plugin update`.
