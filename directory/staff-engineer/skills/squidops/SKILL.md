---
name: squidops
description: Check local development readiness on macOS, Linux or Windows with WSL2. Use for a new laptop, missing tools, sign-in questions or a failed Staff Engineer preflight.
---

# Check the development environment

Ask what the user wants to do, which operating system they use and what they have already checked. On Windows, confirm that the project and tools share the same WSL2 distribution. Ask for a redacted summary of versions and health results. Review only the evidence the user shares. Never run software, start services, change the active engine or access private account data.

For local projects, check for version control, the Node runtime at version 24 or later, workspace support and Docker Compose with Linux containers. Ask which engine is active. On macOS, OrbStack can provide local HTTPS directly. With Docker Desktop or another local engine, check Portless readiness. Distinguish an unreachable service from a browser trust warning.

Check the selected provider separately. For local Infisical, ask whether it is reachable. For Doppler, ask the user to confirm their own sign-in status. Do the same for any optional deployment provider only when relevant. Never request a secret.

Report each requirement as ready, missing or unverified. Separate optional tools from blockers. For each blocker, describe the smallest safe next check and what success would look like.
