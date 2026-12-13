---
name: squidup
description: Check the version and guide an update of an existing Staff Engineer installation through Claude’s native plugin controls. Use for refreshing skills or diagnosing a stale version.
---

# Update an existing installation

Identify the install source and displayed version from Claude's plugin controls or ask the user for them. Do not search their home folder.

- For the Claude directory, published versions arrive through Claude. Have the user check Staff Engineer in the plugin manager and open a fresh session. A GitHub release may still be awaiting directory review.
- For a GitHub marketplace installation, use Claude Code's plugin manager to refresh the marketplace and choose Update for Staff Engineer. Do not install a second copy.
- For a separately installed licensed pack, direct the owner to the update section of the [companion guide](https://github.com/squidcode/staffengineer#directory-companion-tools). Keep the existing installation if an update fails.

Compare the displayed versions and confirm the expected skills are visible. If no version is available, say what remains unverified. Never download code, access a key, run an updater or modify plugin files.
