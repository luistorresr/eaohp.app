#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="./backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# Load credentials from database/.env (script runs from the database/ directory)
[[ -f .env ]] && { set -a; source .env; set +a; }
# Load app database name from superset/.env
[[ -f ../superset/.env ]] && { set -a; source ../superset/.env; set +a; }

DB_ADMIN="${POSTGRES_USER:-postgres}"
DB_NAME="${DB_NAME:-superset}"

usage() {
  echo "Usage: $0 [backup|restore <file>]"
  exit 1
}

backup() {
  mkdir -p "$BACKUP_DIR"
  local file="$BACKUP_DIR/${DB_NAME}_${TIMESTAMP}.sql.gz"
  echo "Backing up $DB_NAME to $file..."
  docker exec postgres-db pg_dump -U "$DB_ADMIN" "$DB_NAME" | gzip > "$file"
  echo "Done: $file"
}

restore() {
  local file="${1:-}"
  if [[ -z "$file" ]]; then
    echo "Error: provide a backup file path"
    usage
  fi
  if [[ ! -f "$file" ]]; then
    echo "Error: file not found: $file"
    exit 1
  fi
  echo "Restoring $DB_NAME from $file..."
  gunzip -c "$file" | docker exec -i postgres-db psql -U "$DB_ADMIN" "$DB_NAME"
  echo "Done."
}

case "${1:-backup}" in
  backup)  backup ;;
  restore) restore "${2:-}" ;;
  *)       usage ;;
esac
