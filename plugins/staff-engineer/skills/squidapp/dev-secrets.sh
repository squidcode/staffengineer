# shellcheck shell=bash
# Seed missing dev defaults without rotating an existing database or changing browser origins.
seed_dev_secrets() {
  local project="$1" app="$2" names password
  if [ "$(sec_provider)" = doppler ]; then
    names="$(doppler secrets --only-names --json -p "$project" -c dev |
      node -e 'const names = JSON.parse(require("node:fs").readFileSync(0, "utf8")); if (!names || Array.isArray(names) || typeof names !== "object") process.exit(1); console.log(Object.keys(names).join("\n"));')" || return 1
  else
    names="$(sec_names "$project" dev)" || return 1
  fi

  if ! grep -qx DATABASE_URL <<<"$names"; then
    if grep -qx POSTGRES_PASSWORD <<<"$names"; then
      password="$(sec_get "$project" dev POSTGRES_PASSWORD)" || return 1
    else
      local project_name
      project_name="$(basename "$PWD")"
      if grep -qxF "name: $app" docker-compose.yml 2>/dev/null; then project_name="$app"; fi
      if docker volume ls -q 2>/dev/null | grep -qx "${COMPOSE_PROJECT_NAME:-$project_name}_pgdata"; then
        echo "The existing Postgres volume keeps its original password. Restore that password in $project/dev before seeding the defaults." >&2
        return 1
      fi
      password="$(openssl rand -hex 16)" || return 1
      sec_put "$project" dev POSTGRES_PASSWORD "$password" || return 1
    fi
    password="$(printf '%s' "$password" | node -e 'process.stdout.write(encodeURIComponent(require("node:fs").readFileSync(0, "utf8")))')" || return 1
    sec_put "$project" dev DATABASE_URL "postgresql://postgres:$password@db:5432/$app" || return 1
  elif ! grep -qx POSTGRES_PASSWORD <<<"$names"; then
    echo "$project/dev already has DATABASE_URL. Set its matching POSTGRES_PASSWORD before scaffolding or repairing the dev stack." >&2
    return 1
  fi

  grep -qx CORS_ORIGINS <<<"$names" || sec_put "$project" dev CORS_ORIGINS "https://$app.local"
}
