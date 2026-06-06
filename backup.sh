#!/usr/bin/env bash
# Full backup — safe to run while all containers are running (no downtime).
# Backs up: PostgreSQL database + Superset uploaded files + env config files.
# Output: a single .tar.gz in ./backups/
set -euo pipefail

BACKUP_BASE="./backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_DIR="$BACKUP_BASE/tmp_$TIMESTAMP"
ARCHIVE="$BACKUP_BASE/backup_${TIMESTAMP}.tar.gz"

mkdir -p "$BACKUP_DIR"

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
  echo "ERROR: No running Superset containers found. Start the stack first."
  rm -rf "$BACKUP_DIR"
  exit 1
fi

# POSTGRES_USER is the admin account; DB_NAME is the Superset app database.
PG_USER="${POSTGRES_USER:-postgres}"
PG_DB="${DB_NAME:-superset}"

echo "========================================"
echo " EAOHP Backup — $(date)"
echo " Output: $ARCHIVE"
echo "========================================"

# ── 1. PostgreSQL ─────────────────────────────────────────────────────────────

echo ""
echo "[1/3] Backing up PostgreSQL ($PG_DB)..."
docker exec "$PG_CONTAINER" pg_dump -U "$PG_USER" "$PG_DB" \
  | gzip > "$BACKUP_DIR/database.sql.gz"
echo "      $(du -h "$BACKUP_DIR/database.sql.gz" | cut -f1)  database.sql.gz"

# ── 2. Superset data volume (uploaded files, thumbnails) ─────────────────────

echo ""
echo "[2/3] Backing up Superset data volume..."
SUPERSET_VOLUME=$(docker inspect "$SUPERSET_CONTAINER" \
  --format '{{range .Mounts}}{{if eq .Destination "/var/lib/superset"}}{{.Name}}{{end}}{{end}}')

if [[ -n "$SUPERSET_VOLUME" ]]; then
  docker run --rm \
    -v "${SUPERSET_VOLUME}:/data:ro" \
    -v "$(cd "$BACKUP_DIR" && pwd):/backups" \
    alpine tar czf /backups/superset_data.tar.gz -C /data .
  echo "      $(du -h "$BACKUP_DIR/superset_data.tar.gz" | cut -f1)  superset_data.tar.gz"
else
  echo "      WARNING: Superset data volume not found, skipping."
fi

# ── 3. Config and env files ───────────────────────────────────────────────────

echo ""
echo "[3/3] Backing up config files..."
for f in superset/.env database/.env traefik/.env local/.env; do
  [[ -f "$f" ]] && cp "$f" "$BACKUP_DIR/$(echo $f | tr '/' '_')" \
    && echo "      $f"
done
cp superset/superset_config.py "$BACKUP_DIR/"
cp -r branding "$BACKUP_DIR/" 2>/dev/null || true

# ── Bundle into single archive ────────────────────────────────────────────────

echo ""
echo "Bundling archive..."
tar czf "$ARCHIVE" -C "$BACKUP_BASE" "tmp_$TIMESTAMP"
rm -rf "$BACKUP_DIR"

echo ""
echo "========================================"
echo " Done: $ARCHIVE"
echo " Size: $(du -h "$ARCHIVE" | cut -f1)"
echo "========================================"
echo ""
echo "To download from the server:"
echo "  scp user@your-server:$(pwd)/$ARCHIVE ./"
