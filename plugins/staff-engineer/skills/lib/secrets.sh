# shellcheck shell=bash
# Secrets provider layer shared by the squid skills. Source AFTER lib/squid.sh:
#   . "$DIR/../lib/squid.sh"; . "$DIR/../lib/secrets.sh"
#
# `.squid/config.yml` → `secrets: doppler` (default) | `secrets: infisical` (self-hosted Infisical).
# Every skill talks to secrets through these functions, never to a provider CLI directly, so
# one setting switches the whole pack. The model is Doppler's: a PROJECT (one per app) holds
# CONFIGS — root configs (dev, stg, prd) and branch configs (`prd_ci`, `stg_preview`, …) that
# inherit every value of their root (`${config%%_*}`) and add their own.
#
#   doppler    the same doppler CLI calls the skills always made (values on stdin, never argv).
#   infisical  Infisical's REST API with curl + jq; no Infisical CLI needed. Built-in project
#              roles are project-wide (env-scoped custom roles are an Enterprise feature), so each
#              config is its own Infisical project `<project>-<config>` (one environment, slug =
#              the config with `_` → `-`): a read-only machine identity on one project sees that
#              config and nothing else. A branch config's identity is a Viewer of its root's
#              project too; reads merge root, then branch (the branch wins), as Doppler does.
#              `dev` lives on the app's LOCAL Infisical (docker compose, squidapp); every other
#              config on the self-hosted production Infisical (squidsecrets).
#
# Tokens. A "token" is what a deployed app or CI job is given to read one config, read-only:
#   doppler    a service token (dp.st.…)                       → env / GitHub secret DOPPLER_TOKEN
#   infisical  a machine identity (universal auth, client secret
#              without expiry, Viewer) packed with what it reads:
#              inf1;<api-url>;<client-id>;<client-secret>;<project-id>:<env>[,<project-id>:<env>]
#                                                               → env / GitHub secret INFISICAL_TOKEN
# The app and CI read it with `.squid/secrets.mjs` (lib/secrets-run.mjs, copied into the app).
#
# Admin credentials (infisical only; same inf1 format without the scope field):
#   dev       .squid/local/credentials.env → INFISICAL_ADMIN_TOKEN (written by squidapp, gitignored)
#   others    $INFISICAL_ADMIN_TOKEN, else the Doppler infra project (infraProject, config prd)
#             → INFISICAL_ADMIN_TOKEN (written by squidsecrets setup).
#
# Nothing here prints a secret value except sec_get / sec_json / sec_token_create, whose output
# callers capture. Values go to curl and doppler on stdin, never as arguments (`ps` shows those).

SQUID_LOCAL_DIR="${SQUID_LOCAL_DIR:-.squid/local}"

# $SQUID_SECRETS overrides the manifest (squidsecrets migrate reads one provider and writes the other)
sec_provider() { if [ -n "${SQUID_SECRETS:-}" ]; then printf '%s\n' "$SQUID_SECRETS"; else squid_get secrets doppler; fi; }
sec_label()    { case "$(sec_provider)" in infisical) echo Infisical ;; *) echo Doppler ;; esac; }
# sec_token_var → the env var / GitHub secret name that carries a token (DOPPLER_TOKEN | INFISICAL_TOKEN)
sec_token_var() { case "$(sec_provider)" in infisical) echo INFISICAL_TOKEN ;; *) echo DOPPLER_TOKEN ;; esac; }
# sec_project <app> → the app's secrets project name (.squid secretsProject, else dopplerProject, else the app)
sec_project() { squid_get secretsProject "$(squid_get dopplerProject "$1")"; }
_sec_root() { printf '%s\n' "${1%%_*}"; }

# ------------------------------------------------------------------------------- infisical ----
_inf_slug() { printf '%s-%s' "$1" "$2" | tr '[:upper:]_' '[:lower:]-'; }   # project slug of <project> <config>
_inf_env()  { printf '%s' "$1" | tr '[:upper:]_' '[:lower:]-'; }           # environment slug of <config>
_inf_inst() { [ "${1%%_*}" = dev ] && echo local || echo prod; }   # dev + its branches: local

# _inf_admin_cred <config> → the admin credential (inf1;api;id;secret;) of the instance that holds it
_inf_admin_cred() {
  local f="$SQUID_LOCAL_DIR/credentials.env" v=""
  if [ "$(_inf_inst "$1")" = local ]; then
    [ -f "$f" ] && v="$(sed -n 's/^INFISICAL_ADMIN_TOKEN=//p' "$f" | head -1)"
    [ -n "$v" ] || { echo "No local Infisical credentials ($f). Scaffold with squidapp (secrets: infisical), or run squidsecrets local." >&2; return 1; }
  else
    v="${INFISICAL_ADMIN_TOKEN:-}"
    if [ -z "$v" ] && command -v doppler >/dev/null 2>&1; then
      v="$(doppler secrets get INFISICAL_ADMIN_TOKEN --plain -p "$(squid_get infraProject "${INFRA_PROJECT:-infra-master}")" -c "${INFRA_CONFIG:-prd}" 2>/dev/null || true)"
    fi
    [ -n "$v" ] || { echo "No production Infisical: INFISICAL_ADMIN_TOKEN is not in the infra project $(squid_get infraProject "${INFRA_PROJECT:-infra-master}")/${INFRA_CONFIG:-prd}. Set it up with squidsecrets (premium): squidsecrets setup." >&2; return 1; }
  fi
  printf '%s\n' "$v"
}

# _inf_api <api field of a credential> → the base URL. `local` = the app's own compose service `secrets`,
# reached on its loopback-only published port (never by its .local name: mDNS could let another host
# on the LAN answer and receive the credentials).
_inf_api() {
  local hp
  if [ "$1" = local ]; then
    hp="$(docker compose port secrets 8080 2>/dev/null | tail -1)"
    [ -n "$hp" ] || { docker compose up -d --wait secrets >/dev/null 2>&1 && hp="$(docker compose port secrets 8080 2>/dev/null | tail -1)"; }
    if [[ "$hp" =~ ^127\.0\.0\.1:[0-9]{1,5}$ ]]; then printf 'http://%s\n' "$hp"; else echo "The local Infisical (compose service secrets) has no 127.0.0.1 port: run from the app root, docker compose up -d secrets." >&2; return 1; fi
  else
    _inf_safe "$1" && [[ "${1%/}" != *://*/* ]] || return 1
    printf '%s\n' "${1%/}"
  fi
}
# _inf_safe <url> — credentials only go over https, or plain http to a loopback address
_inf_safe() {
  if [[ "$1" =~ ^https://([a-zA-Z0-9.-]+|\[::1\])(:[0-9]{1,5})?(/|$) ||
        "$1" =~ ^http://(127\.0\.0\.1|localhost|\[::1\])(:[0-9]{1,5})?(/|$) ]]; then return 0; fi
  echo "Infisical requires HTTPS or a loopback HTTP address without user info." >&2
  return 1
}

# _inf_http <method> <url> <access-token|-> [body on stdin when 5th arg is "body"] → body; rc 1 outside HTTP 2xx
_inf_http() {
  local m="$1" url="$2" at="$3" out code
  _inf_safe "$url" || return 1
  if [ "${4:-}" = body ]; then
    if [ "$at" = - ]; then out="$(curl -q --globoff -sS -X "$m" "$url" -H 'Content-Type: application/json' --data-binary @- -w '\n%{http_code}')" || return 1
    else out="$(curl -q --globoff -sS -X "$m" "$url" -H @<(printf 'Authorization: Bearer %s\n' "$at") -H 'Content-Type: application/json' --data-binary @- -w '\n%{http_code}')" || return 1; fi
  else
    out="$(curl -q --globoff -sS -X "$m" "$url" -H @<(printf 'Authorization: Bearer %s\n' "$at") -w '\n%{http_code}')" || return 1
  fi
  code="${out##*$'\n'}"; printf '%s\n' "${out%$'\n'*}"
  [ "$code" -ge 200 ] && [ "$code" -lt 300 ] 2>/dev/null
}

# _inf_login <config> → sets _INF_API and _INF_AT (an access token) for that config's instance
_INF_AT_local="" _INF_AT_prod="" _INF_API_local="" _INF_API_prod="" _INF_CRED_local="" _INF_CRED_prod=""
_inf_login() {
  local inst cred v api id secret rest r CRED_API
  inst="$(_inf_inst "$1")"
  if [ "$inst" = local ] && [ -n "$_INF_AT_local" ]; then _INF_API="$_INF_API_local"; _INF_CRED_API="$_INF_CRED_local"; _INF_AT="$_INF_AT_local"; return 0; fi
  if [ "$inst" = prod ] && [ -n "$_INF_AT_prod" ]; then _INF_API="$_INF_API_prod"; _INF_CRED_API="$_INF_CRED_prod"; _INF_AT="$_INF_AT_prod"; return 0; fi
  cred="$(_inf_admin_cred "$1")" || return 1
  IFS=';' read -r v api id secret rest <<<"$cred"
  [ "$v" = inf1 ] && [ -n "$api" ] && [ -n "$id" ] && [ -n "$secret" ] || { echo "Malformed Infisical admin credential for the $inst instance." >&2; return 1; }
  CRED_API="$api"; api="$(_inf_api "$api")" || return 1
  r="$(printf '%s' "$secret" | jq -Rs --arg i "$id" '{clientId: $i, clientSecret: .}' \
       | _inf_http POST "$api/api/v1/auth/universal-auth/login" - body)" \
    || { echo "Infisical login failed at $api ($(printf '%s' "$r" | jq -r '.message // empty' 2>/dev/null))." >&2; return 1; }
  _INF_API="$api"; _INF_CRED_API="$CRED_API"; _INF_AT="$(printf '%s' "$r" | jq -r '.accessToken // empty')"
  [ -n "$_INF_AT" ] || { echo "Infisical login at $api returned no access token." >&2; return 1; }
  if [ "$inst" = local ]; then _INF_API_local="$_INF_API"; _INF_CRED_local="$_INF_CRED_API"; _INF_AT_local="$_INF_AT"; else _INF_API_prod="$_INF_API"; _INF_CRED_prod="$_INF_CRED_API"; _INF_AT_prod="$_INF_AT"; fi
}
_inf() { _inf_http "$1" "$_INF_API$2" "$_INF_AT" "${3:-}"; }   # _inf <method> <path> [body]

# _inf_pid <project> <config> → Infisical project id (empty + rc 1 when absent)
_inf_pid() {
  local id
  _inf_login "$2" || return 1
  id="$(_inf GET "/api/v1/projects/slug/$(_inf_slug "$1" "$2")" 2>/dev/null | jq -r '.id // .project.id // empty' 2>/dev/null)"
  [ -n "$id" ] && printf '%s\n' "$id"
}

_inf_ensure() {   # _inf_ensure <project> <config>: the config's project + its one environment
  local slug env r pid
  slug="$(_inf_slug "$1" "$2")"; env="$(_inf_env "$2")"
  pid="$(_inf_pid "$1" "$2")" || {
    _inf_login "$2" || return 1
    r="$(jq -nc --arg s "$slug" '{projectName: $s, slug: $s, type: "secret-manager"}' | _inf POST /api/v1/projects body)" \
      || { echo "Infisical: could not create project $slug: $(printf '%s' "$r" | jq -c '.message' 2>/dev/null)" >&2; return 1; }
    pid="$(printf '%s' "$r" | jq -r '.project.id')"
    # a new project comes with dev/staging/prod: keep only this config's environment
    if ! printf '%s' "$r" | jq -e --arg e "$env" 'any(.project.environments[]?; .slug == $e)' >/dev/null; then
      jq -nc --arg n "$2" --arg e "$env" '{name: $n, slug: $e}' | _inf POST "/api/v1/projects/$pid/environments" body >/dev/null \
        || { echo "Infisical: could not create environment $env in $slug." >&2; return 1; }
    fi
    for id in $(printf '%s' "$r" | jq -r --arg e "$env" '.project.environments[]? | select(.slug != $e) | .id'); do
      _inf DELETE "/api/v1/projects/$pid/environments/$id" >/dev/null 2>&1 || true
    done
  }
}

# _inf_scopes <project> <config> → pid:env[,pid:env] in read order (root first)
_inf_scopes() {
  local root p s=""
  root="$(_sec_root "$2")"
  if [ "$root" != "$2" ]; then p="$(_inf_pid "$1" "$root")" || return 1; s="$p:$(_inf_env "$root"),"; fi
  p="$(_inf_pid "$1" "$2")" || return 1
  printf '%s%s:%s\n' "$s" "$p" "$(_inf_env "$2")"
}

# _inf_json <project> <config> → {"KEY":"value",…} merged root → branch
_inf_json() {
  local sc pe pid env acc='{}' r
  sc="$(_inf_scopes "$1" "$2")" || return 1
  for pe in ${sc//,/ }; do
    pid="${pe%%:*}"; env="${pe#*:}"
    r="$(_inf GET "/api/v4/secrets?projectId=$pid&environment=$env&secretPath=%2F&expandSecretReferences=true")" || return 1
    acc="$(jq -c --argjson a "$acc" '$a + ([.secrets[]? | {(.secretKey): .secretValue}] | add // {})' <<<"$r")"
  done
  printf '%s\n' "$acc"
}

# ---------------------------------------------------------------------------------- public ----
# sec_require — the provider's tools are installed and logged in (dies otherwise)
sec_require() {
  case "$(sec_provider)" in
    infisical)
      for c in curl jq; do command -v "$c" >/dev/null || { echo "$c not found. Install it in this shell" >&2; exit 1; }; done ;;
    *)
      command -v doppler >/dev/null || { echo "doppler not found. Install it in this shell" >&2; exit 1; }
      doppler me >/dev/null 2>&1 || { echo "Doppler not logged in: doppler login" >&2; exit 1; } ;;
  esac
}

sec_project_exists() {   # sec_project_exists <project> [config=prd] (Infisical: does that config exist)
  case "$(sec_provider)" in
    infisical) _inf_login "${2:-prd}" || return 1; _inf_pid "$1" "${2:-prd}" >/dev/null 2>&1 ;;
    *) doppler projects get "$1" >/dev/null 2>&1 ;;
  esac
}
sec_project_ensure() {   # sec_project_ensure <project> — Doppler project (Infisical: per config, see sec_config_ensure)
  case "$(sec_provider)" in
    infisical) return 0 ;;
    *) doppler projects create "$1" >/dev/null 2>&1 || true ;;
  esac
}
sec_config_exists() {   # sec_config_exists <project> <config>
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1; _inf_pid "$1" "$2" >/dev/null 2>&1 ;;
    *) doppler configs get "$2" -p "$1" >/dev/null 2>&1 ;;
  esac
}
# sec_config_ensure <project> <config> [root] — a config; with <root>, a branch config of it.
# Doppler: `configs create` (as the skills always did); Infisical: the config's project.
sec_config_ensure() {
  sec_config_exists "$1" "$2" && return 0
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1; [ -z "${3:-}" ] || _inf_ensure "$1" "$3" || return 1; _inf_ensure "$1" "$2" ;;
    *) if [ -n "${3:-}" ]; then doppler configs create "$2" -p "$1" -e "$3" >/dev/null; else doppler configs create "$2" -p "$1"; fi ;;
  esac
}
# sec_env_ensure <project> <config> <Name> — a root config that may need its environment created
sec_env_ensure() {
  sec_config_exists "$1" "$2" && return 0
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1; _inf_ensure "$1" "$2" ;;
    *) doppler environments create "$3" "$2" -p "$1" >/dev/null ;;
  esac
}
sec_config_delete() {   # sec_config_delete <project> <config> — with its tokens
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1
      local pid; pid="$(_inf_pid "$1" "$2")" || return 0
      sec_token_revoke "$1" "$2" "" >/dev/null
      _inf DELETE "/api/v1/projects/$pid" >/dev/null ;;
    *) doppler configs delete "$2" -p "$1" -y >/dev/null ;;
  esac
}

sec_get() {   # sec_get <project> <config> <KEY> → the value (rc 1 when absent)
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1; local v; v="$(_inf_json "$1" "$2" 2>/dev/null | jq -r --arg k "$3" '.[$k] // empty')"; [ -n "$v" ] && printf '%s\n' "$v" ;;
    *) doppler secrets get "$3" --plain -p "$1" -c "$2" 2>/dev/null ;;
  esac
}
sec_set() {   # sec_set <project> <config> <KEY>   (value on stdin)
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1
      local pid env body r
      pid="$(_inf_pid "$1" "$2")" || { echo "Infisical: no config $2 in $1." >&2; return 1; }
      env="$(_inf_env "$2")"
      body="$(jq -Rs --arg p "$pid" --arg e "$env" '{projectId: $p, environment: $e, secretPath: "/", secretValue: .}')"
      r="$(printf '%s' "$body" | _inf POST "/api/v4/secrets/$3" body)" && return 0
      printf '%s' "$r" | grep -qi 'already exist' || { echo "Infisical: could not set $3 in $1/$2: $(printf '%s' "$r" | jq -c '.message' 2>/dev/null)" >&2; return 1; }
      printf '%s' "$body" | _inf PATCH "/api/v4/secrets/$3" body >/dev/null ;;
    *) doppler secrets set "$3" -p "$1" -c "$2" >/dev/null ;;
  esac
}
sec_put() { printf '%s' "$4" | sec_set "$1" "$2" "$3"; }   # sec_put <project> <config> <KEY> <value>
# sec_put_many <project> <config> KEY=value… — several at once (each value goes on stdin)
sec_put_many() { local p="$1" c="$2" kv; shift 2; for kv in "$@"; do sec_put "$p" "$c" "${kv%%=*}" "${kv#*=}" || return 1; done; }
sec_unset() {   # sec_unset <project> <config> <KEY>
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1
      local pid; pid="$(_inf_pid "$1" "$2")" || return 0
      jq -nc --arg p "$pid" --arg e "$(_inf_env "$2")" '{projectId: $p, environment: $e, secretPath: "/"}' \
        | _inf DELETE "/api/v4/secrets/$3" body >/dev/null 2>&1 || true ;;
    *) doppler secrets delete "$3" -p "$1" -c "$2" -y >/dev/null ;;
  esac
}
sec_json() {   # sec_json <project> <config> → {"KEY":"value",…} (Doppler adds DOPPLER_* metadata)
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1; _inf_json "$1" "$2" ;;
    *) doppler secrets download --no-file --format json -p "$1" -c "$2" ;;
  esac
}
sec_names() {   # sec_names <project> <config> → key names, sorted (no provider metadata)
  sec_json "$1" "$2" 2>/dev/null | jq -r 'keys[] | select(startswith("DOPPLER_") | not)' 2>/dev/null | sort
}

# sec_token_create <project> <config> <name> [ttl-seconds] → a NEW read-only token for that config (rc 1 if
# the name is taken). With a ttl (Infisical): its client secret expires then and logs in once at most.
sec_token_create() {
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1
      local slug sc org iid r cid cs pe
      slug="$(_inf_slug "$1" "$2")"
      sc="$(_inf_scopes "$1" "$2")" || return 1
      sec_token_names "$1" "$2" | grep -qx -- "$3" && { echo "Infisical: token name $3 is taken in $slug." >&2; return 1; }
      pe="${sc##*,}"
      org="$(_inf GET "/api/v1/projects/${pe%%:*}" | jq -r '.project.orgId // .orgId // empty')"
      [ -n "$org" ] || { echo "Infisical: could not find the organization of $slug." >&2; return 1; }
      r="$(jq -nc --arg n "$slug/$3" --arg o "$org" '{name: $n, organizationId: $o, role: "no-access"}' | _inf POST /api/v1/identities body)" || return 1
      iid="$(printf '%s' "$r" | jq -r '.identity.id')"
      cid="$(jq -nc '{accessTokenTTL: 3600, accessTokenMaxTTL: 3600, accessTokenNumUsesLimit: 0,
              accessTokenTrustedIps: [{ipAddress: "0.0.0.0/0"}, {ipAddress: "::/0"}],
              clientSecretTrustedIps: [{ipAddress: "0.0.0.0/0"}, {ipAddress: "::/0"}]}' \
            | _inf POST "/api/v1/auth/universal-auth/identities/$iid" body | jq -r '.identityUniversalAuth.clientId // empty')"
      cs="$(jq -nc --argjson t "${4:-0}" '{description: "squid", ttl: $t, numUsesLimit: (if $t > 0 then 1 else 0 end)}' \
            | _inf POST "/api/v1/auth/universal-auth/identities/$iid/client-secrets" body | jq -r '.clientSecret // empty')"
      [ -n "$cid" ] && [ -n "$cs" ] || { echo "Infisical: could not give $slug/$3 a client secret." >&2; _inf DELETE "/api/v1/identities/$iid" >/dev/null 2>&1; return 1; }
      for pe in ${sc//,/ }; do
        jq -nc '{role: "viewer"}' | _inf POST "/api/v1/projects/${pe%%:*}/memberships/identities/$iid" body >/dev/null \
          || { echo "Infisical: could not make $slug/$3 a viewer." >&2; _inf DELETE "/api/v1/identities/$iid" >/dev/null 2>&1; return 1; }
      done
      printf 'inf1;%s;%s;%s;%s\n' "$_INF_CRED_API" "$cid" "$cs" "$sc" ;;
    *) doppler configs tokens create "$3" --plain -p "$1" -c "$2" 2>/dev/null ;;
  esac
}
_inf_identities() {   # _inf_identities <project> <config> → "id<TAB>name" of this config's tokens
  local slug pid org
  slug="$(_inf_slug "$1" "$2")"; pid="$(_inf_pid "$1" "$2")" || return 0
  org="$(_inf GET "/api/v1/projects/$pid" | jq -r '.project.orgId // .orgId // empty')"
  _inf GET "/api/v1/identities?orgId=$org&limit=1000" | jq -r --arg p "$slug/" \
    '.identities[]? | (.identity // .) | select(.name | startswith($p)) | "\(.id)\t\(.name | ltrimstr($p))"'
}
sec_token_names() {   # sec_token_names <project> <config> → names of the config's tokens
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1; _inf_identities "$1" "$2" | cut -f2 ;;
    *) doppler configs tokens -p "$1" -c "$2" --json 2>/dev/null | jq -r '.[]?.name' 2>/dev/null ;;
  esac
}
sec_token_revoke() {   # sec_token_revoke <project> <config> <name-prefix> [exact] — revokes the matching tokens, says how many
  local n=0 id name
  case "$(sec_provider)" in
    infisical) _inf_login "$2" || return 1
      while IFS=$'\t' read -r id name; do
        if [ "${4:-}" = exact ]; then [ "$name" = "$3" ] || continue; else case "$name" in "$3"*) ;; *) continue ;; esac; fi
        _inf DELETE "/api/v1/identities/$id" >/dev/null 2>&1 && n=$((n + 1))
      done < <(_inf_identities "$1" "$2") ;;
    *)
      for id in $(doppler configs tokens -p "$1" -c "$2" --json 2>/dev/null | jq -r --arg p "$3" --arg x "${4:-}" '.[]? | select(if $x == "exact" then .name == $p else (.name | startswith($p)) end) | .slug' 2>/dev/null); do
        doppler configs tokens revoke "$id" -p "$1" -c "$2" >/dev/null 2>&1 && n=$((n + 1))
      done ;;
  esac
  printf '%s\n' "$n"
}

# sec_run <project> <config> -- <command…> — run a command with the config's secrets in its env
sec_run() {
  local p="$1" c="$2"; shift 2; [ "${1:-}" = -- ] && shift
  case "$(sec_provider)" in
    infisical)
      # a token for this run only: its client secret logs in once and expires in 5 minutes, and exactly
      # this token is revoked when the run ends, however it ends (other runs' tokens are untouched)
      local name tok runner; name="run-$(date +%s)-$$-$RANDOM"; runner="$(dirname "${BASH_SOURCE[0]}")/secrets-run.mjs"
      tok="$(sec_token_create "$p" "$c" "$name" 300)" || return 1
      ( INFISICAL_TOKEN="$tok" node "$runner" run -- "$@" <&0 & cp=$!   # <&0: keeps stdin (a bare & would not)
        trap 'sec_token_revoke "$p" "$c" "$name" exact >/dev/null 2>&1' EXIT
        trap 'kill -INT "$cp" 2>/dev/null; wait "$cp"; exit 130' INT; trap 'kill -TERM "$cp" 2>/dev/null; wait "$cp"; exit 143' TERM
        wait "$cp" ) ;;
    *) doppler run -p "$p" -c "$c" -- "$@" ;;
  esac
}

# sec_dir_setup <project> <config> — make `<runner> -- cmd` in this directory read that config
sec_dir_setup() {
  case "$(sec_provider)" in
    infisical) return 0 ;;   # the app reads .squid/local/credentials.env (squidapp writes it)
    *) doppler setup -p "$1" -c "$2" --no-interactive ;;
  esac
}

# sec_run_hint → how a developer runs a command with dev secrets in this app
sec_run_hint() { case "$(sec_provider)" in infisical) echo "npm run secrets --" ;; *) echo "doppler run --" ;; esac; }

# Local Infisical works before a production instance exists. Never send its credentials to production.
sec_addon_prod() {
  [ "$(sec_provider)" = infisical ] || return 0
  _inf_admin_cred prd >/dev/null 2>&1 && return 0
  echo "Local setup only. Production was skipped because production Infisical credentials are unavailable. Run squidsecrets setup and retry before deploying." >&2
  return 1
}

sec_local_hint() {
  if [ -f .squid/local.mjs ]; then echo "npm run local (prints HTTPS addresses)"
  else echo "$(sec_run_hint) docker compose up"; fi
}

# sec_runner_install — put the runner the app, its images and CI use at .squid/secrets.mjs
sec_runner_install() {
  mkdir -p .squid
  cmp -s "$(dirname "${BASH_SOURCE[0]}")/secrets-run.mjs" .squid/secrets.mjs 2>/dev/null \
    || cp "$(dirname "${BASH_SOURCE[0]}")/secrets-run.mjs" .squid/secrets.mjs
}

# sec_render_ci <file> — a workflow / CI script rendered from a (Doppler) template, made to use the
# configured provider. Doppler: unchanged. Infisical: the Doppler CLI steps become the runner
# (.squid/secrets.mjs, plain node, no CLI to install) and DOPPLER_TOKEN… names become INFISICAL_TOKEN….
sec_render_ci() {
  [ "$(sec_provider)" = infisical ] || return 0
  local tmp; tmp="$(mktemp)"
  sed -e 's#uses: dopplerhq/cli-action@v3#uses: actions/setup-node@v6#' \
      -e 's#doppler secrets get \([A-Z0-9_]*\) --plain#node .squid/secrets.mjs get \1#g' \
      -e 's#doppler secrets download --no-file --format \([a-z]*\)#node .squid/secrets.mjs download --format \1#g' \
      -e 's#doppler run -- #node .squid/secrets.mjs run -- #g' -e 's#`doppler run`#`node .squid/secrets.mjs run`#g' \
      -e 's#DOPPLER_TOKEN#INFISICAL_TOKEN#g' \
      -e 's#Doppler#Infisical#g' "$1" > "$tmp" && cat "$tmp" > "$1"
  rm -f "$tmp"
}
