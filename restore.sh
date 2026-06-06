#!/usr/bin/env bash
# Restore from a backup produced by backup.sh.
# Usage: bash restore.sh <backup_file.tar.gz>
#
# Run this AFTER the stack is up but BEFORE superset init has been run
# on a fresh server (or on top of an existing install to overwrite data).
set -euo pipefail

ARCHIVE="${1:-}"

if [[ -z "$ARCHIVE" || ! -f "$ARCHIVE" ]]; then
  echo "Usage: bash restore.sh <backup_file.tar.gz>"
  echo ""
  echo "Available backups:"
  ls -lht ./backups/*.tar.gz 2>/dev/null || echo "  (none found in ./backups/)"
  exit 1
fi

echo "========================================"
echo " EAOHP Restore — $(date)"
echo " Source: $ARCHIVE"
echo "========================================"
echo ""
echo "WARNING: This will overwrite existing data."
read -rp "Type 'yes' to continue: " confirm
[[ "$confirm" != "yes" ]] && echo "Aborted." && exit 1

# ── Extract archive ───────────────────────────────────────────────────────────

WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT

echo ""
echo "Extracting archive..."
tar xzf "$ARCHIVE" -C "$WORK_DIR"
BACKUP_DIR=$(find "$WORK_DIR" -mindepth 1 -maxdepth 1 -type d | head -1)

# ── Detect running environment and load credentials ───────────────────────────

if docker ps --format '{{.Names}}' | grep -q "^superset_app$"; then
  PG_CONTAINER="postgres-db"
  SUPERSET_CONTAINER="superset_app"
  [[ -f database/.env ]] && { set -a; source database/.env; set +a; }
  [[ -f superset/.env  ]] && { set -a; source superset/.env;  set +a; }
elif docker ps --format '{{.Names}}' | grep -q "^eaohp-local-superset$"; then
  PG_CONTAINER="eaohp-local-postgres"
  SUPERSET_CONTAINER="eaohp-local-superset"
  [[ -f local/.env ]] && { set -a; source local/.env; set +a; }
else
  echo "ERROR: No running Superset containers found. Start the stack first, then restore."
  exit 1
fi

# POSTGRES_USER is the admin account used for DROP/CREATE.
# DB_USER / DB_NAME identify the app database and its owner.
PG_ADMIN="${POSTGRES_USER:-postgres}"
PG_DB="${DB_NAME:-superset}"
APP_USER="${DB_USER:-superset}"

# ── 1. PostgreSQL ─────────────────────────────────────────────────────────────

if [[ -f "$BACKUP_DIR/database.sql.gz" ]]; then
  echo ""
  echo "[1/3] Restoring PostgreSQL..."

  # Terminate any active connections to the target database
  docker exec "$PG_CONTAINER" psql -U "$PG_ADMIN" postgres -c \
    "SELECT pg_terminate_backend(pid) FROM pg_stat_activity
     WHERE datname='$PG_DB' AND pid <> pg_backend_pid();" > /dev/null

  # Drop and recreate with correct ownership
  docker exec "$PG_CONTAINER" psql -U "$PG_ADMIN" postgres -c \
    "DROP DATABASE IF EXISTS \"$PG_DB\";"
  docker exec "$PG_CONTAINER" psql -U "$PG_ADMIN" postgres -c \
    "CREATE DATABASE \"$PG_DB\" OWNER \"$APP_USER\";"

  # Restore the dump (admin can honour ownership statements inside the dump)
  gunzip -c "$BACKUP_DIR/database.sql.gz" \
    | docker exec -i "$PG_CONTAINER" psql -U "$PG_ADMIN" "$PG_DB" > /dev/null

  echo "      PostgreSQL restored."
else
  echo "[1/3] No database backup found, skipping."
fi

# ── 2. Superset data volume ───────────────────────────────────────────────────

if [[ -f "$BACKUP_DIR/superset_data.tar.gz" ]]; then
  echo ""
  echo "[2/3] Restoring Superset data volume..."
  SUPERSET_VOLUME=$(docker inspect "$SUPERSET_CONTAINER" \
    --format '{{range .Mounts}}{{if eq .Destination "/var/lib/superset"}}{{.Name}}{{end}}{{end}}')

  if [[ -n "$SUPERSET_VOLUME" ]]; then
    docker run --rm \
      -v "${SUPERSET_VOLUME}:/data" \
      -v "$BACKUP_DIR:/backups:ro" \
      alpine sh -c "rm -rf /data/* && tar xzf /backups/superset_data.tar.gz -C /data"
    echo "      Superset data volume restored."
  else
    echo "      WARNING: Superset data volume not found, skipping."
  fi
else
  echo "[2/3] No Superset data backup found, skipping."
fi

# ── 3. Run DB migrations to ensure schema is current ─────────────────────────

echo ""
echo "[3/3] Running database migrations..."
docker exec "$SUPERSET_CONTAINER" superset db upgrade
echo "      Migrations complete."

echo ""
echo "========================================"
echo " Restore complete."
echo " Restart the stack to apply all changes:"
if [[ "$SUPERSET_CONTAINER" == "eaohp-local-superset" ]]; then
  echo "   .\setup-local.ps1 -Down && .\setup-local.ps1"
else
  echo "   make restart"
fi
echo "========================================"
