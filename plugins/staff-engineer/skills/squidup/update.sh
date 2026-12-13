#!/usr/bin/env bash
set -euo pipefail
# Update the installed squid skills to the latest.
#   no license    → refresh the FREE skills from the public Staff Engineer repo
#   license saved → download the full pack from staffengineer.dev with the license key,
#                   verify its sha256, and only then swap it in (every skill, or none)
#
# usage: update.sh [--force]       --force reinstalls the full pack even when it is current
# env:   SQUID_LICENSE_KEY   use this key for this run instead of the saved one
#                            (it is not saved here; squidupgrade saves keys)
#        CLAUDE_SKILLS_DIR   where the skills live (default ~/.claude/skills)
#        SQUID_PACK_URL      full-pack endpoint (default https://staffengineer.dev/api/pack)
#        SQUID_FREE_REPO     public repo of the free skills
#        SQUID_LOCK_WAIT     seconds to wait for another update that is installing (default 60)
# Never prompts, so it is safe to run unattended. Exit 0 = updated or already current.
# Non-zero = it failed and says why, and the installed skills are as they were
# (3 = the license key was rejected, 4 = the download service could not be used right now).
# One update installs at a time, and a run that was killed halfway is undone by the next one.
SKILLS_DIR="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
FREE_REPO="${SQUID_FREE_REPO:-https://github.com/squidcode/staffengineer.git}"
PLUGIN_SKILLS="plugins/staff-engineer/skills"
FREE_ITEMS="lib squidops squidapp squidadopt squidhelp squidup squidupgrade"   # lib is squidapp's ../lib helper
PACK_URL="${SQUID_PACK_URL:-https://staffengineer.dev/api/pack}"; PACK_URL="${PACK_URL%/}"
HELP_URL="${SQUID_SHOP_URL:-https://staffengineer.dev/pricing}"
VERSION_NAME=.staff-engineer-version
VERSION_FILE="$SKILLS_DIR/$VERSION_NAME"
TRANSACTION="$SKILLS_DIR/.staff-engineer-transaction"
DISCARD="$SKILLS_DIR/.staff-engineer-discard"
LOCK="$SKILLS_DIR/.staff-engineer-lock"                             # held while the skills are being replaced
LOCK_WAIT="${SQUID_LOCK_WAIT:-60}"; case "$LOCK_WAIT" in ""|*[!0-9]*) LOCK_WAIT=60 ;; esac
LOCK_MAX_AGE=10                                                     # minutes; an install takes seconds

DIR="$(cd "$(dirname "$0")" && pwd -P)"
UPGRADE="$(dirname "$DIR")/squidupgrade/upgrade.sh"
. "$DIR/license.sh"

tmp=""; locked=""

die() { echo "✗ $1" >&2; exit "${2:-1}"; }

# running <pid> → true while a process with that pid exists
running() { case "$1" in ""|*[!0-9]*) return 1 ;; esac; kill -0 "$1" 2>/dev/null; }

# lock_stale → true when the lock was left behind by a run that is gone: its pid is no longer
# running (or is this run's own, given out again), or the lock is older than any install could
# take, which also covers a pid that another program has been given since, and a run killed
# before it wrote its pid.
lock_stale() {
  local pid; pid="$(head -n 1 "$LOCK" 2>/dev/null || true)"
  if [ -n "$pid" ] && { [ "$pid" = "$$" ] || ! running "$pid"; }; then return 0; fi
  [ -n "$(find "$LOCK" -maxdepth 0 -mmin +"$LOCK_MAX_AGE" 2>/dev/null)" ]
}

# create_new <file> [text] — make the file with that text, and fail if it is already there.
# The shell does this itself, in one step (noclobber opens with O_EXCL), so of two runs at
# the same moment exactly one succeeds. Not `mkdir`: it is a separate program, and the one in
# Ubuntu 26.04 (uutils coreutils 0.10) lets both of two simultaneous calls succeed.
create_new() { ( set -o noclobber; printf '%s' "${2:-}" > "$1" ) 2>/dev/null; }

# lock — only one run at a time replaces skills: two runs swapping the same directories undo
# each other's work. The lock is a file that holds the owner's pid (see create_new) and is
# removed in cleanup(). A second run waits for it, up to LOCK_WAIT seconds. A stale lock
# (see lock_stale) never blocks updates for good: it is taken over. Of several waiting runs
# only one may remove it — the one that makes $LOCK.break — and it looks again first, so a
# lock that another run has just taken is never removed.
lock() {
  local waited=0
  [ -z "$locked" ] || return 0
  mkdir -p "$SKILLS_DIR"
  [ -w "$SKILLS_DIR" ] || die "Cannot write to $SKILLS_DIR. Nothing was changed."
  until create_new "$LOCK" "$$"; do
    find "$LOCK.break" -maxdepth 0 -mmin +"$LOCK_MAX_AGE" -exec rm -rf {} \; 2>/dev/null || true
    if lock_stale && create_new "$LOCK.break"; then
      ! lock_stale || rm -rf "$LOCK"
      rm -rf "$LOCK.break"
      continue
    fi
    [ "$waited" -lt "$LOCK_WAIT" ] ||
      die "Another update of these skills is installing right now (pid $(head -n 1 "$LOCK" 2>/dev/null || echo unknown)). Nothing was changed by this run. Run it again when that one has finished."
    sleep 1; waited=$((waited + 1))
  done
  locked=1
}
unlock() { [ -z "$locked" ] || { rm -rf "$LOCK"; locked=""; }; }

# abandoned <staging-dir> → true when the run that made it (the pid in its name) is gone
abandoned() { [ -d "$1" ] && { [ "${1##*.}" = "$$" ] || ! running "${1##*.}"; }; }

# Recover interrupted installs made by older updaters. Their staging directories
# .staff-engineer-new.<pid> and .staff-engineer-old.<pid> are still there, and if it died in
# the middle of the swap the installed skills are part new, part old, with one missing.
#   • Its "new" directory still holds skills → the swap never completed and the version file
#     was not written: every skill it had moved aside is put back, as its own cleanup() would
#     have done, so the install matches the version file again.
#   • Its "new" directory is empty or gone → the swap was complete: the old copies are deleted,
#     except one whose skill is missing from the install, which is put back rather than lost.
# Both directories are then removed. Directories of a run that is still alive are left alone.
recover_legacy() {
  local d n mid put
  for d in "$SKILLS_DIR"/.staff-engineer-old.*; do
    abandoned "$d" || continue
    put=""; mid="$(ls -A "$SKILLS_DIR/.staff-engineer-new.${d##*.}" 2>/dev/null || true)"
    for n in "$d"/*; do
      if [ ! -e "$n" ] && [ ! -L "$n" ]; then continue; fi
      if [ -n "$mid" ] || { [ ! -e "$SKILLS_DIR/${n##*/}" ] && [ ! -L "$SKILLS_DIR/${n##*/}" ]; }; then
        rm -rf "${SKILLS_DIR:?}/${n##*/}"; mv "$n" "$SKILLS_DIR/${n##*/}"; put=1
      fi
    done
    [ -z "$put" ] || echo "An earlier update was interrupted halfway. The skills it had replaced were put back."
    rm -rf "$d"
  done
  for d in "$SKILLS_DIR"/.staff-engineer-new.*; do
    if abandoned "$d"; then rm -rf "$d"; fi
  done
  return 0
}

exists() { [ -e "$1" ] || [ -L "$1" ]; }

# Record which paths started absent before renaming any. Restoring a backup by rename
# also clears its rollback entry, so recovery can itself be interrupted and retried.
finish_transaction() {
  local backup absent name
  rm -rf "$DISCARD" || return 1
  [ -d "$TRANSACTION" ] || return 0
  if [ -d "$TRANSACTION/ready" ] && [ ! -d "$TRANSACTION/committed" ]; then
    for backup in "$TRANSACTION/old"/* "$TRANSACTION/old/$VERSION_NAME"; do
      exists "$backup" || continue
      name="${backup##*/}"
      rm -rf "${SKILLS_DIR:?}/$name" && mv "$backup" "$SKILLS_DIR/$name" || return 1
    done
    for absent in "$TRANSACTION/absent"/* "$TRANSACTION/absent/$VERSION_NAME"; do
      [ -f "$absent" ] || continue
      rm -rf "${SKILLS_DIR:?}/${absent##*/}" || return 1
    done
    echo "An update was interrupted. The previous skills and version were put back." >&2
  fi
  # Retire the journal before removing any of its contents.
  mv "$TRANSACTION" "$DISCARD" && rm -rf "$DISCARD"
}

recover() {
  finish_transaction || die "Could not recover $TRANSACTION. Fix the filesystem error and retry."
  recover_legacy
}

cleanup() {
  local rc=$?
  set +e
  if [ -n "$locked" ] && ! finish_transaction; then
    echo "✗ Could not finish cleaning up the update. Fix the filesystem error and retry." >&2
    rc=1
  fi
  [ -z "$tmp" ] || rm -rf "$tmp"
  unlock
  exit "$rc"
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
  elif command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | cut -d' ' -f1
  else openssl dgst -sha256 "$1" | sed 's/^.*= *//'
  fi
}

# json_field <name> <file> → the string value of a top-level field (no jq needed)
json_field() { { sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$2" 2>/dev/null || true; } | head -n 1; }

# http_get <url> <outfile> <max-seconds> → the HTTP status on stdout (000 = no answer).
# The key travels in a header read from a private file, so it never shows in the process list.
http_get() {
  local code
  code="$(curl -q --globoff -sS --max-time "$3" -A squidup -o "$2" -w '%{http_code}' \
    -H @"$tmp/auth" -H 'Accept: application/json, application/zip' "$1" 2>/dev/null || true)"
  printf '%s' "${code:-000}"
}

# http_fail <status> <body-file> — explain a non-200 answer and stop. Nothing was changed yet.
http_fail() {
  local code="$1" err msg
  err="$(json_field error "$2")"; msg="$(json_field message "$2")"
  case "$code:$err" in
    401:missing_license|403:invalid_license)
      cat >&2 <<EOF
✗ The license key was rejected (HTTP $code). ${msg:-It is not a valid license key.}
  Nothing was changed: your installed skills are as they were.
  • Compare the saved key with the one in your purchase email, then save the right one:
      SQUID_LICENSE_KEY='<license-key>' $UPGRADE
  • No longer licensed? Go back to free updates:
      $UPGRADE --forget
  • Help, or to buy a license: $HELP_URL
EOF
      exit 3 ;;
    000:*) die "Could not reach $PACK_URL. Nothing was changed. Check the connection and try again." 4 ;;
    503:*) die "The download service cannot be used right now (HTTP 503). ${msg:-Try again later.} Nothing was changed." 4 ;;
    *)     die "Unexpected answer from $PACK_URL (HTTP $code). Nothing was changed. If it keeps happening: $HELP_URL" ;;
  esac
}

# An empty version removes the paid marker as part of the free update.
install_skills() {
  local src="$1" version="$2" names="$3" n
  lock
  recover
  mkdir "$TRANSACTION" "$TRANSACTION/new" "$TRANSACTION/old" "$TRANSACTION/absent"
  for n in $names; do cp -R "$src/$n" "$TRANSACTION/new/$n"; done
  if [ -n "$version" ]; then printf '%s\n' "$version" > "$TRANSACTION/new/$VERSION_NAME"; fi
  for n in $names "$VERSION_NAME"; do
    if ! exists "$SKILLS_DIR/$n"; then : > "$TRANSACTION/absent/$n"; fi
  done
  mkdir "$TRANSACTION/ready"

  for n in $names "$VERSION_NAME"; do
    if exists "$SKILLS_DIR/$n"; then mv "$SKILLS_DIR/$n" "$TRANSACTION/old/$n"; fi
    if exists "$TRANSACTION/new/$n"; then mv "$TRANSACTION/new/$n" "$SKILLS_DIR/$n"; fi
  done
  mkdir "$TRANSACTION/committed"
  for n in $names; do echo "  ✓ $n"; done
}

paid_update() {
  local key="$1" force="$2" code version sha installed got d n names=""
  # No arbitrary license recipients. The local distribution tests use an isolated loopback server.
  if [[ "$PACK_URL" != https://staffengineer.dev/api/pack && ! "$PACK_URL" =~ ^http://127\.0\.0\.1:[0-9]{1,5}/api/pack$ ]]; then
    die "Unsupported pack endpoint. No license was sent."
  fi
  command -v curl >/dev/null 2>&1 || die "curl is needed to download the full pack."
  command -v unzip >/dev/null 2>&1 || die "unzip is needed to install the full pack."
  tmp="$(mktemp -d)"
  ( umask 077; printf 'Authorization: Bearer %s\n' "$key" > "$tmp/auth" )

  echo "Checking for the latest full Staff Engineer pack …"
  code="$(http_get "$PACK_URL/latest" "$tmp/latest.json" 30)"
  [ "$code" = 200 ] || http_fail "$code" "$tmp/latest.json"
  version="$(json_field version "$tmp/latest.json")"
  sha="$(json_field sha256 "$tmp/latest.json")"
  case "$version" in ""|[!0-9A-Za-z]*|*[!0-9A-Za-z._-]*) die "Unexpected answer from $PACK_URL/latest. Nothing was changed." ;; esac
  printf '%s' "$sha" | grep -Eq '^[0-9a-f]{64}$' || die "Unexpected answer from $PACK_URL/latest. Nothing was changed."

  if [ -d "$SKILLS_DIR" ]; then
    lock
    recover
    installed="$(head -n 1 "$VERSION_FILE" 2>/dev/null || true)"
    unlock
  else
    installed=""
  fi
  if [ "$installed" = "$version" ] && [ "$force" != 1 ]; then
    echo "Already up to date: full pack $version."
    return 0
  fi

  echo "Downloading full pack $version …"
  code="$(http_get "$PACK_URL/download?version=$version" "$tmp/pack.zip" 300)"
  [ "$code" = 200 ] || http_fail "$code" "$tmp/pack.zip"
  got="$(sha256_of "$tmp/pack.zip")"
  [ "$got" = "$sha" ] || die "The download does not match its published checksum (incomplete or altered). Nothing was changed. Try again."

  mkdir "$tmp/pack"
  unzip -q "$tmp/pack.zip" -d "$tmp/pack" || die "The downloaded pack could not be unpacked. Nothing was changed."
  [ "$(head -n 1 "$tmp/pack/VERSION" 2>/dev/null || true)" = "$version" ] || die "The downloaded pack is not version $version. Nothing was changed."

  for d in "$tmp/pack"/*/; do
    n="$(basename "$d")"
    case "$n" in ""|*[!a-z0-9-]*) continue ;; esac
    if [ "$n" = lib ] || [ -f "$tmp/pack/$n/SKILL.md" ]; then names="$names $n"; fi
  done
  [ -n "$names" ] || die "The downloaded pack has no skills in it. Nothing was changed."
  install_skills "$tmp/pack" "$version" "$names"
  echo "Done: full pack $version${installed:+ (was $installed)}. Restart Claude Code (or /reload) to pick up changes."
}

free_update() {
  echo "Updating free Staff Engineer skills from $FREE_REPO …"
  tmp="$(mktemp -d)"
  git clone --depth 1 "$FREE_REPO" "$tmp/se" >/dev/null 2>&1 || { echo "clone failed (is the repo public yet?)" >&2; exit 1; }
  local src="$tmp/se/$PLUGIN_SKILLS" s
  for s in $FREE_ITEMS; do
    [ -d "$src/$s" ] || die "The free pack is missing $s. Nothing was changed."
    [ "$s" = lib ] || [ -f "$src/$s/SKILL.md" ] || die "The free pack is missing $s/SKILL.md. Nothing was changed."
  done
  install_skills "$src" "" "$FREE_ITEMS"
  echo "Done — restart Claude Code (or /reload) to pick up changes. (Marketplace users: /plugin update.)"
}

# Everything runs from main, so bash has read the whole file before the update replaces it.
main() {
  local force=0 key arg
  for arg in "$@"; do
    case "$arg" in
      --force) force=1 ;;
      -h|--help) sed -n '3,18s/^# \{0,1\}//p' "$0"; return 0 ;;
      *) echo "update.sh: unknown argument (usage: update.sh [--force])" >&2; exit 2 ;;
    esac
  done
  trap cleanup EXIT
  trap 'exit 130' INT TERM HUP
  if [ -d "$SKILLS_DIR" ]; then
    lock
    recover
    unlock
  fi

  key="$(printf '%s' "${SQUID_LICENSE_KEY:-}" | tr -d '[:space:]')"
  if [ -z "$key" ]; then
    # A saved key that cannot be read is not "no license": the free update would overwrite the
    # full pack. license_read has said what is wrong.
    key="$(license_read)" || exit 1
    key="$(printf '%s' "$key" | tr -d '[:space:]')"
  fi
  if [ -n "$key" ]; then paid_update "$key" "$force"; else free_update; fi
}
main "$@"; exit
