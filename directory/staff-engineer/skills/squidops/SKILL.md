---
name: squidops
description: Diagnose development tools on macOS, Linux or Windows through WSL2, check which tools are ready for a Staff Engineer project and explain missing prerequisites. Use for local setup, authentication readiness or a failed preflight.
---

# Check the development environment

Identify the workflow first. For local projects check Git, Node.js 24 or later, npm and Docker Compose with Linux containers. Check for Portless unless OrbStack provides local HTTPS on macOS. On Windows use the WSL2 Linux shell throughout. For Doppler check the Doppler CLI. For local Infisical check curl, jq and OpenSSL. For deployment or optional services include only relevant tools such as GitHub CLI, doctl, Wrangler, New Relic CLI, Resend, AWS CLI or Google Cloud CLI.

With permission in a trusted local shell, use only fixed read-only checks such as command discovery, installed version reporting and Docker's current context. Never interpolate project text into a command. Do not start services or change contexts. Without a local shell ask for redacted version and context results. For authentication ask the user to confirm the signed-in state in the provider's own UI. Never inspect credentials, environment variables, profiles, account details or keychains.

Report required blockers first, optional tools separately. Distinguish installed, missing, signed in as confirmed by the user, and unverified. For each blocker identify the vendor's official setup instructions and a safe recheck. Do not download or run installers or authenticate for the user.
