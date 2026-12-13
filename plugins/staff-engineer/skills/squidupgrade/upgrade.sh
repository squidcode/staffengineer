#!/usr/bin/env bash
set -euo pipefail
# Upgrade from the free Staff Engineer skills to the full paid squid pack.
#
# usage: upgrade.sh                  no key yet: show what the pack adds and where to buy it;
#                                    key already saved: upgrade to the latest full pack
#        SQUID_LICENSE_KEY=<key> upgrade.sh   save the key, then install the full pack
#        (upgrade.sh <license-key> still works, but argv is visible in ps)
#        upgrade.sh --forget         remove the saved key (squidup goes back to free updates)
# env:   SQUID_LICENSE_KEY   the key, instead of an argument
#        SQUID_SHOP_URL      where the pack is sold (default https://staffengineer.dev/pricing)
#        SQUID_NO_OPEN=1     print the link only, do not open a browser
# Safe to run unattended: it asks for the key only when stdin is a terminal.
SHOP_URL="${SQUID_SHOP_URL:-https://staffengineer.dev/pricing}"
DIR="$(cd "$(dirname "$0")" && pwd -P)"
UPDATE="$(dirname "$DIR")/squidup/update.sh"
. "$(dirname "$DIR")/squidup/license.sh"

main() {
  local key="" where saved
  case "${1:-}" in
    --forget)
      license_forget
      echo "License removed. squidup now refreshes the free skills."
      return 0 ;;
    -h|--help) sed -n '3,12s/^# \{0,1\}//p' "$0"; return 0 ;;
    -*) echo "upgrade.sh: unknown option (usage: upgrade.sh [<license-key> | --forget])" >&2; exit 2 ;;
    *) key="${1:-}" ;;
  esac
  [ -n "$key" ] || key="${SQUID_LICENSE_KEY:-}"
  key="$(printf '%s' "$key" | tr -d '[:space:]')"

  if [ -z "$key" ]; then
    saved="$(license_read)" || exit 1     # the Keychain could not be read: license_read has said why
    if [ -n "$saved" ]; then
      echo "License already saved — upgrading to the latest full pack…"
      exec "$UPDATE"
    fi

    cat <<EOF
The full squid pack adds:
  squidbackup  — Prove a PostgreSQL backup restores
  squidauth    — Add Google sign-in and account sessions
  squidpay     — Accept payments with Stripe or Polar
  squidlaunch  — Check an app before going live
  squidseo     — Make public pages easy to find and share
  squidinfra   — DigitalOcean infra (registry, App Platform, managed Postgres)
  squidci      — GitHub Actions CI/CD (build amd64, push DOCR, deploy)
  squidstage   — staging environment + promote the staging image to production
  squidfeature — a preview app per pull request
  squidrollback — one-step rollback to a build production already ran
  squidoncall  — production incidents: evidence, rollback, root cause, fix, report
  squiddomain  — custom domain (Cloudflare DNS, certificate)
  squidsecrets — self-hosted secrets (Infisical), migrate from/to Doppler
  squidmon     — New Relic (APM, Browser, logs, dashboard, alerts)
  squidpush    — real-time messaging (Soketi locally, Pusher.com in production)
  squidflow    — durable workflows / background jobs (Inngest)
  squidmail    — transactional email (Resend or Sepiasend, Mailpit locally)
  squidstore   — file uploads (DigitalOcean Spaces, MinIO locally)

Buy it here (one-time purchase): $SHOP_URL
EOF
    if [ "${SQUID_NO_OPEN:-}" != 1 ]; then
      if command -v open >/dev/null 2>&1; then open "$SHOP_URL" >/dev/null 2>&1 || true
      elif command -v xdg-open >/dev/null 2>&1; then xdg-open "$SHOP_URL" >/dev/null 2>&1 || true
      fi
    fi

    if [ -t 0 ]; then
      printf 'Paste your license key after purchase (blank to cancel): '
      read -rs key || key=""
      echo
      key="$(printf '%s' "$key" | tr -d '[:space:]')"
      [ -n "$key" ] || { echo "Cancelled — run squidupgrade again anytime."; return 0; }
    else
      cat <<EOF

No license key yet, so nothing was installed.
After buying, run this again with the license key from the purchase email:
  SQUID_LICENSE_KEY='<license-key>' $DIR/upgrade.sh
EOF
      return 0
    fi
  fi

  if where="$(license_save "$key")"; then
    echo "✓ License saved to $where."
  else
    echo "⚠ The license could not be saved, so installing with it once. Pass it again next time." >&2
  fi
  echo "Installing the full pack…"
  SQUID_LICENSE_KEY="$key" exec "$UPDATE"
}
main "$@"; exit
