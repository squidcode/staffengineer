#!/usr/bin/env bash
set -euo pipefail
# squidhelp — list installed squid skills, or detail one.
#   help.sh            → one-liner per installed squid* skill
#   help.sh <name>     → full description + doc body of that skill
DIR="$(cd "$(dirname "$0")" && pwd -P)"   # -P resolves the install symlink
BASE="$(dirname "$DIR")"                   # sibling skills live here (tier-aware: only what's installed)

# One frontmatter value. A YAML single-quoted value is unwrapped ('it''s' → it's), so the quoting never reaches the user.
field() { sed -n -E "s/^$1:[[:space:]]*//p" "$2" | head -1 | sed -E "/^'.*'[[:space:]]*\$/{s/^'//;s/'[[:space:]]*\$//;s/''/'/g;}"; }

want="${1:-}"
if [ -n "$want" ]; then
  d="$BASE/$want"; [ -d "$d" ] || d="$BASE/squid$want"
  [ -f "$d/SKILL.md" ] || { echo "No such skill: $want" >&2; echo "Run 'squidhelp' to see what's installed." >&2; exit 1; }
  printf '\n# %s\n\n%s\n\n' "$(field name "$d/SKILL.md")" "$(field description "$d/SKILL.md")"
  awk '/^---[[:space:]]*$/{n++; next} n>=2' "$d/SKILL.md"   # doc body (after frontmatter)
  exit 0
fi

# Installed version: the full pack's version file (squidup), else the free plugin's manifest.
ver="$(cat "$BASE/.staff-engineer-version" 2>/dev/null || sed -n -E 's/.*"version":[[:space:]]*"([^"]+)".*/\1/p' "$BASE/../.claude-plugin/plugin.json" 2>/dev/null | head -1 || true)"
printf '\nsquid skills%s — run `squidhelp <name>` for detail:\n\n' "${ver:+ (Staff Engineer $ver)}"
for d in "$BASE"/squid*/; do
  [ -f "$d/SKILL.md" ] || continue
  name="$(field name "$d/SKILL.md")"
  raw="$(field description "$d/SKILL.md" | sed -E 's/ — .*$//; s/\. .*$//')"
  one="$(printf '%s' "$raw" | cut -c1-92)"
  [ "${#raw}" -gt 92 ] && one="${one% *}…"
  printf '  %-13s %s\n' "$name" "$one"
done
printf '\n'
