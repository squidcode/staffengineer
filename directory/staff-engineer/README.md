# Staff Engineer

Take an existing repository through a compatibility review or get a new Next.js, NestJS and PostgreSQL project running on macOS, Linux or Windows through WSL2. Ask “Could we adopt this app without rewriting it?” or “Help me start a local app called orbit.”

- **squidadopt** maps your project and gives you a reversible migration plan.
- **squidops** checks tool availability and helps diagnose setup issues.
- **squidapp** prepares a project-specific setup, guides you through the local generator and verifies its output.
- **squidhelp** explains the six workflows and identifies the next step.
- **squidup** guides updates through Claude’s plugin controls.
- **squidupgrade** walks existing license holders through private activation outside chat.

## What runs and where

This directory edition contains written instructions. It can review selected project files and use local, read-only tool checks with permission. In a chat without workspace access, provide redacted project details. It never needs a secret. It includes no executable, hook, connector, tracking or background service. It sends nothing to Staff Engineer or other external services.

On macOS, Linux or inside WSL2 on Windows you run the optional [project generator or activation tool](https://github.com/squidcode/staffengineer#directory-companion-tools) yourself. The separate generator downloads dependencies and uses local Infisical or your Doppler account. The separate activation tool uses your license to retrieve the full pack from Staff Engineer. The directory plugin cannot perform either installation on your behalf.

[Privacy](https://staffengineer.dev/privacy) · [Support](mailto:support@staffengineer.dev)
