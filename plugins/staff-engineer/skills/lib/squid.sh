# shellcheck shell=bash
# Shared config helpers for squid skills. Flat YAML manifest at .squid/config.yml in the
# app repo. Missing file or key → the caller's opinionated default. No yq dependency
# (flat `key: value` only — valid YAML, readable with grep/sed). Source from a skill:
#   DIR="$(cd "$(dirname "$0")" && pwd -P)"; . "$DIR/../lib/squid.sh"
SQUID_CONFIG="${SQUID_CONFIG:-.squid/config.yml}"

# squid_get <key> [default] → value (default if unset/absent)
squid_get() {
  local v=""
  [ -f "$SQUID_CONFIG" ] && v="$(grep -E "^$1:[[:space:]]" "$SQUID_CONFIG" 2>/dev/null | head -1 \
    | sed -E "s/^$1:[[:space:]]*//; s/[[:space:]]*#.*$//; s/[[:space:]]*$//")"
  [ -n "$v" ] && printf '%s\n' "$v" || printf '%s\n' "${2:-}"
}

# squid_init — create the manifest with a header if it doesn't exist yet
squid_init() {
  [ -f "$SQUID_CONFIG" ] && return 0
  mkdir -p "$(dirname "$SQUID_CONFIG")"
  printf '%s\n' "# squid manifest — skills read this. Missing key = opinionated default. Edit to deviate." > "$SQUID_CONFIG"
}

# squid_set <key> <value> — force-write (records a decision). Portable (no sed -i).
squid_set() {
  squid_init
  if grep -qE "^$1:" "$SQUID_CONFIG"; then
    local tmp; tmp="$(mktemp)"
    sed -E "s|^$1:.*|$1: $2|" "$SQUID_CONFIG" > "$tmp" && mv "$tmp" "$SQUID_CONFIG"
  else
    printf '%s: %s\n' "$1" "$2" >> "$SQUID_CONFIG"
  fi
}

# squid_default <key> <value> — seed a default only if the key is absent (never clobbers a user edit)
squid_default() {
  grep -qE "^$1:" "$SQUID_CONFIG" 2>/dev/null || squid_set "$1" "$2"
}

# squid_esm <pkg-dir> — true when that package is an ES module ("type": "module")
squid_esm() {
  grep -Eq '"type"[[:space:]]*:[[:space:]]*"module"' "$1/package.json" 2>/dev/null
}

# squid_cp_ts <template> <dest> <pkg-dir> — install a TypeScript template so it passes the
# app's own gates (typecheck, format:check) as copied:
#  - An ES-module package (what `nest new` generates from NestJS 12 on) must import
#    relative files WITH the .js suffix: tsc rejects the bare form there (TS2307) and Node
#    cannot load it. Templates are written extensionless (right for CommonJS, and for
#    jest, which doesn't map ./x.js to x.ts), so the suffix is added here when needed.
#  - Then the app's own prettier, if installed, restyles the file: quote style and width
#    differ per service, and one file failing format:check blocks the app's pre-commit.
squid_cp_ts() {
  if squid_esm "$3"; then
    sed -E "s#(from '\./[^']+)'#\1.js'#" "$1" > "$2"
  else
    cp "$1" "$2"
  fi
  [ -x node_modules/.bin/prettier ] && node_modules/.bin/prettier --write "$2" >/dev/null 2>&1 || true
}

# squid_compose_env <service> VAR... — forward env vars into one service of the dev compose
# by adding `- VAR=${VAR:-}` to its `environment:` (the key is created if the service has none).
# Why: `doppler run -- docker compose up` puts the secrets in COMPOSE's own environment only;
# a container receives nothing its service doesn't list. A skill that sets a new secret must
# list it here too, or the app never sees it.
# Idempotent (a VAR the service already lists is left alone). No yq and no marker comments:
# the service is found by its key under `services:` and entries go after its last existing
# one, in the form the file already uses (list or mapping). `:-` keeps compose quiet when a
# config doesn't define the var. File: $SQUID_COMPOSE (default docker-compose.yml).
# Returns 1 when the file or service is missing or `environment:` isn't block-style. Also when
# the service has no `environment:` of its own but merges one in (`<<: *anchor`): a key added
# to the service would REPLACE the inherited one, so the file is left alone and stderr says why.
squid_compose_env() {
  local file="${SQUID_COMPOSE:-docker-compose.yml}" svc="$1" tmp rc=0
  shift
  [ -f "$file" ] || return 1
  tmp="$(mktemp)"
  awk -v svc="$svc" -v vars="$*" '
    function indent(s) { match(s, /^ */); return RLENGTH }
    function pad(n,   s) { s = ""; while (n-- > 0) s = s " "; return s }
    # brings_env(name) → 1 when the block anchored as &name has an `environment:` key, or may
    # have one (it merges another block, is written inline, or is not in this file)
    function brings_env(name,   j, k, p, pre, rest, aj, bi, ind) {
      for (j = 1; j <= NR; j++) {
        p = index(L[j], "&" name)
        if (!p || L[j] ~ /^[ \t]*#/) continue
        pre = substr(L[j], 1, p - 1); rest = substr(L[j], p + length(name) + 1)
        if (rest !~ /^([ \t]|$)/ || pre !~ /[:-][ \t]+$/) continue   # &name-longer, or not an anchor
        if (rest !~ /^[ \t]*(#.*)?$/) return 1                       # inline value: not parsed here
        aj = indent(L[j]); bi = 0
        for (k = j + 1; k <= NR; k++) {
          if (L[k] ~ /^[ \t]*(#.*)?$/) continue
          ind = indent(L[k])
          if (ind <= aj) break
          if (!bi) bi = ind
          if (ind == bi && L[k] ~ /^ *["\047]?(environment|<<)["\047]?[ \t]*:/) return 1
        }
        return 0
      }
      return 1
    }
    { L[NR] = $0 }
    END {
      # 1. the service block: `<svc>:` at the indent of the keys directly under `services:`
      top = 0; start = 0; stop = NR + 1; si = -1
      for (i = 1; i <= NR; i++) {
        if (L[i] ~ /^[ \t]*(#.*)?$/) continue              # blank/comment: never a boundary
        ind = indent(L[i])
        if (start && ind <= si) { stop = i; break }
        if (ind == 0) { top = (L[i] ~ /^services:[ \t]*(#.*)?$/); continue }
        if (!top || start) continue
        if (si < 0) si = ind
        if (ind == si && L[i] ~ ("^ *" svc ":[ \t]*(#.*)?$")) start = i
      }
      if (!start) exit 1
      # 2. its `environment:` key and entries (`- A=b`, `- A`, or `A: b`)
      env = 0; last = 0; ci = 0; form = ""; epad = ""
      for (i = start + 1; i < stop; i++) {
        if (L[i] ~ /^[ \t]*(#.*)?$/) continue
        ind = indent(L[i])
        if (!ci) ci = ind
        if (!env) {
          if (ind == ci && L[i] ~ /^ *environment:/) {
            if (L[i] !~ /^ *environment:[ \t]*(#.*)?$/) exit 1   # inline {…}/[…]: not ours to edit
            env = i; last = i
          }
          continue
        }
        # an entry is deeper than the key, or a `- item` at the key indent (both valid YAML)
        if (ind < ci || (ind == ci && L[i] !~ /^ *-/)) break
        if (form == "") { form = (L[i] ~ /^ *-/) ? "list" : "map"; epad = pad(ind) }
        last = i
        name = L[i]; sub(/^ *(-[ \t]*)?["\047]?/, "", name); sub(/[=: \t"\047].*$/, "", name)
        have[name] = 1
      }
      # 3. no `environment:` of its own: refuse (exit 2) when a merge key brings one in
      if (!env) for (i = start + 1; i < stop; i++) {
        if (L[i] ~ /^[ \t]*(#.*)?$/ || indent(L[i]) != ci) continue
        if (L[i] !~ /^ *["\047]?<<["\047]?[ \t]*:/) continue
        val = L[i]; sub(/^[^:]*:/, "", val)                 # the merge value, incl. a block list below it
        for (k = i + 1; k < stop; k++) {
          if (L[k] ~ /^[ \t]*(#.*)?$/) continue
          if (indent(L[k]) < ci || (indent(L[k]) == ci && L[k] !~ /^ *-/)) break
          val = val " " L[k]
        }
        if (val !~ /\*/) { if (val ~ /environment/) exit 2; continue }   # inline {…} map
        gsub(/\[|\]|\{|\}|,/, " ", val)
        while (match(val, /\*[^ \t]+/)) {
          name = substr(val, RSTART + 1, RLENGTH - 1); val = substr(val, RSTART + RLENGTH)
          if (brings_env(name)) exit 2                      # (it calls match(): RSTART is gone after it)
        }
      }
      if (!ci) ci = si + 2
      if (form == "") { form = "list"; epad = pad(ci + 2) }
      n = split(vars, V, " "); m = 0
      for (k = 1; k <= n; k++) if (!(V[k] in have)) { have[V[k]] = 1; add[++m] = V[k] }
      for (i = 1; i <= NR; i++) {
        print L[i]
        if (m && i == (env ? last : start)) {
          if (!env) print pad(ci) "environment:"
          for (k = 1; k <= m; k++)
            print epad (form == "map" ? add[k] ": ${" add[k] ":-}" : "- " add[k] "=${" add[k] ":-}")
        }
      }
    }' "$file" > "$tmp" || rc=$?
  if [ "$rc" = 0 ]; then
    cmp -s "$tmp" "$file" || cat "$tmp" > "$file"   # cat, not mv: keep the file's own mode
    rm -f "$tmp"
  else
    rm -f "$tmp"
    [ "$rc" != 2 ] || echo "squid_compose_env: service '$svc' in $file has no environment: of its own, and the block it merges in (<<: *anchor) has one, or may have one. A key added to the service would replace the inherited one, so $file was left as it is — list the variables in the merged block instead." >&2
    return 1
  fi
}
