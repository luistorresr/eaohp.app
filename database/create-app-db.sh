#!/usr/bin/env bash
# Creates app databases and users that do not already exist.
# Safe to run any time — never drops, truncates, or modifies existing objects.
#
# Usage: bash database/create-app-db.sh <admin-env> <container> <app-env> [app-env ...]
#
# admin-env  Path to the database .env file (must define POSTGRES_USER/PASSWORD).
# container  Name of the running postgres container.
# app-env    Path to an app .env file. Each must define DB_USER, DB_PASSWORD, DB_NAME.
#
# Example (production):
#   bash database/create-app-db.sh database/.env postgres-db superset/.env
#
# Example (local):
#   bash database/create-app-db.sh local/.env eaohp-local-postgres local/.env
set -euo pipefail

ADMIN_ENV="${1:-}"
CONTAINER="${2:-}"

if [[ -z "$ADMIN_ENV" || -z "$CONTAINER" ]]; then
  echo "Usage: bash database/create-app-db.sh <admin-env> <container> <app-env> [app-env ...]" >&2
  exit 1
fi

shift 2
APP_ENVS=("$@")

if [[ ${#APP_ENVS[@]} -eq 0 ]]; then
  echo "ERROR: at least one app-env file is required" >&2
  exit 1
fi

if [[ ! -f "$ADMIN_ENV" ]]; then
  echo "ERROR: admin env file not found: $ADMIN_ENV" >&2
  exit 1
fi

if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER}$"; then
  echo "ERROR: container '${CONTAINER}' is not running" >&2
  exit 1
fi

# Load admin credentials
set -a
# shellcheck disable=SC1090
source "$ADMIN_ENV"
set +a

psql_admin() {
  docker exec "$CONTAINER" psql -U "$POSTGRES_USER" "$@"
}

create_app_db() {
  local db="$1" user="$2" password="$3"

  echo "  → user '${user}'"
  psql_admin -c "CREATE USER IF NOT EXISTS \"${user}\" WITH PASSWORD '${password}';"

  local db_exists
  db_exists=$(psql_admin -tAc "SELECT 1 FROM pg_database WHERE datname='${db}'")
  if [[ "$db_exists" == "1" ]]; then
    echo "  → database '${db}' already exists — skipping"
  else
    echo "  → creating database '${db}'"
    psql_admin -c "CREATE DATABASE \"${db}\" OWNER \"${user}\";"
  fi

  # GRANT is idempotent — safe to always run
  psql_admin -c "GRANT ALL PRIVILEGES ON DATABASE \"${db}\" TO \"${user}\";"
}

for app_env in "${APP_ENVS[@]}"; do
  if [[ ! -f "$app_env" ]]; then
    echo "ERROR: app env file not found: $app_env" >&2
    exit 1
  fi

  # Load app credentials into a subshell to avoid leaking between apps
  db_info=$(
    set -a
    # shellcheck disable=SC1090
    source "$app_env"
    echo "${DB_NAME}:${DB_USER}:${DB_PASSWORD}"
  )

  IFS=':' read -r db user password <<< "$db_info"

  if [[ -z "$db" || -z "$user" || -z "$password" ]]; then
    echo "ERROR: $app_env must define DB_NAME, DB_USER, and DB_PASSWORD" >&2
    exit 1
  fi

  echo "=== $app_env → database '${db}' ==="
  create_app_db "$db" "$user" "$password"
  echo ""
done

echo "Done."
