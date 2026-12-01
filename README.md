# eaohp.app — Apache Superset Deployment

A production-ready Docker deployment of [Apache Superset](https://superset.apache.org/) with Traefik reverse proxy, PostgreSQL, Redis, and Komodo for container management. Includes a full local development stack for Windows/Linux/Mac.

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Local Development](#local-development)
   - [Windows (PowerShell)](#windows-powershell)
   - [Linux / Mac](#linux--mac)
   - [Verifying the stack is healthy](#verifying-the-stack-is-healthy)
3. [Production Server](#production-server)
   - [First-time setup](#first-time-setup)
   - [Start the stack](#start-the-stack)
   - [Initialize Superset](#initialize-superset)
   - [Day-to-day operations](#day-to-day-operations)
4. [Komodo Container Management](#komodo-container-management)
5. [Backup](#backup)
   - [What gets backed up](#what-gets-backed-up)
   - [Run a backup](#run-a-backup)
   - [Restore from backup](#restore-from-backup)
   - [Automated (scheduled) backups](#automated-scheduled-backups)
   - [Safety rules](#safety-rules)
5. [Directory Structure](#directory-structure)

---

## Prerequisites

| Requirement | Version | Notes |
|-------------|---------|-------|
| Docker Desktop | 24+ | Must be running before any command |
| Docker Compose | v2 (bundled) | `docker compose` (no hyphen) |
| GNU Make | any | Linux/Mac production only |
| PowerShell | 5.1+ | Windows local dev only |
| `tar` | any | Built into Windows 10+, Linux, Mac |

---

## Local Development

The local stack runs entirely on `localhost:8088` over plain HTTP — no domain, no TLS, no `.env` editing required.

### Windows (PowerShell)

Open a PowerShell terminal in the project root.

**Step 1 — Start the stack**

```powershell
.\setup-local.ps1
```

This script:
- Copies `local/.env.example` → `local/.env` on first run (safe defaults, no editing needed)
- Starts all containers (`postgres`, `redis`, `superset`, `celery-worker`, `celery-beat`)
- Waits up to 3 minutes for Superset to report healthy
- Runs DB migrations (`superset db upgrade`)
- Initializes roles and permissions (`superset init`)
- Creates the admin user `admin / admin`

When it finishes you will see:

```
========================================
  Superset is ready!
  URL:      http://localhost:8088
  Username: admin
  Password: admin
========================================
```

**Step 2 — Open Superset**

Navigate to [http://localhost:8088](http://localhost:8088) and log in with `admin / admin`.

**Other local commands (Windows)**

```powershell
.\setup-local.ps1 -Logs     # Tail live logs from all containers
.\setup-local.ps1 -Status   # Show container health and port bindings
.\setup-local.ps1 -Down     # Stop containers (keeps data volumes)
.\setup-local.ps1 -Destroy  # Stop containers AND delete all data (irreversible)
```

---

### Linux / Mac

Open a terminal in the project root.

**Step 1 — Start the stack**

```bash
make local-up
```

This copies `local/.env.example` → `local/.env` automatically.

**Step 2 — Initialize Superset** _(first run only)_

```bash
make local-init
```

This runs DB migrations, sets up roles, and creates `admin / admin`.

**Step 3 — Open Superset**

Navigate to [http://localhost:8088](http://localhost:8088) and log in with `admin / admin`.

**Other local commands (Linux/Mac)**

```bash
make local-logs     # Tail live logs
make local-status   # Show container health
make local-down     # Stop containers (keeps data)
make local-destroy  # Stop containers AND wipe all data (irreversible)
```

---

### Verifying the stack is healthy

All three services expose health checks. You can confirm they are ready with:

```bash
# Should return "OK"
curl http://localhost:8088/health

# Check individual container health
docker inspect --format "{{.State.Health.Status}}" eaohp-local-superset
docker inspect --format "{{.State.Health.Status}}" eaohp-local-postgres
docker inspect --format "{{.State.Health.Status}}" eaohp-local-redis
```

Check Celery worker activity:

```bash
docker exec eaohp-local-celery-worker \
  celery -A superset.tasks.celery_app:app inspect active
```

---

## Production Server

The production stack uses three separate Docker Compose files that start in dependency order:

```
database/   →   traefik/   →   superset/
(postgres + redis)   (SSL proxy)   (app + celery)
```

### First-time setup

**Step 1 — Copy environment templates**

```bash
make setup
```

This creates `database/.env`, `traefik/.env`, and `superset/.env` from the `.env.example` files. You **must** edit each file before continuing.

**Step 2 — Edit `database/.env`**

```env
POSTGRES_PASSWORD=<strong-password>
REDIS_PASSWORD=<strong-password>
```

**Step 3 — Edit `traefik/.env`**

```env
TRAEFIK_EMAIL=you@example.com          # Let's Encrypt notifications
TRAEFIK_DOMAIN=proxy.your-domain.com   # Traefik dashboard domain
TRAEFIK_DASHBOARD_USERS=admin:<htpasswd-hash>
```

**Step 4 — Edit `superset/.env`**

```env
SECRET_KEY=<generate with: openssl rand -base64 42>
DATABASE_URL=postgresql://superset:<db-password>@postgres:5432/superset
REDIS_PASSWORD=<same-as-database/.env>
SUPERSET_DOMAIN=your-domain.com
```

> **Important:** `SECRET_KEY` must be set. The app refuses to start with the default placeholder.

---

### Start the stack

```bash
make up
```

This starts all three stacks in the correct order. Wait until all containers are healthy before proceeding.

```bash
make status   # Verify all containers are "Up (healthy)"
```

---

### Initialize Superset

Run this **once** after the first `make up`:

```bash
make init-superset
```

This runs DB migrations and initializes roles. Then create an admin user:

```bash
docker exec -it superset_app superset fab create-admin
```

Superset is now accessible at `https://your-domain.com`.

---

### Day-to-day operations

```bash
make up        # Start all stacks
make down      # Stop all stacks
make restart   # Stop then start
make logs      # Tail logs from all stacks
make status    # Show container status
```

---

## Komodo Container Management

[Komodo](https://komo.do) provides a web UI to monitor, manage, and deploy all containers across the stack.

### Local development

Komodo starts automatically with the local stack (`.\setup-local.ps1` or `make local-up`). Open it at [http://localhost:9120](http://localhost:9120).

No configuration is needed — local credentials use safe defaults.

### Production

**Step 1 — Copy and fill in the env file**

```bash
cp komodo/.env.example komodo/.env
```

Edit `komodo/.env`:

```env
KOMODO_DOMAIN=containers.eaohp.app
KOMODO_JWT_SECRET=<openssl rand -base64 32>
KOMODO_PASSKEYS=<openssl rand -base64 32>
KOMODO_MONGO_PASSWORD=<strong-password>
```

> `KOMODO_PASSKEYS` is the shared secret between Core and the Periphery agent. Generate the same value for both — they are already wired together in the compose file.

**Step 2 — Start Komodo**

```bash
make komodo-up
```

Or as part of the full stack:

```bash
make up   # starts database → traefik → superset → komodo
```

**Step 3 — Open the UI and add the server**

Navigate to `https://containers.eaohp.app`. On first login, create an admin account.

Then add this server as a managed host:
- Go to **Servers → Add Server**
- Address: `http://komodo-periphery:8120`
- Passkey: the value you set in `KOMODO_PASSKEYS`

**Komodo commands**

```bash
make komodo-up      # Start Komodo
make komodo-down    # Stop Komodo
make komodo-logs    # Tail logs
make komodo-status  # Container status
```

---

## Backup

Backup scripts run **live against running containers** — no downtime required.

### What gets backed up

| File inside archive | Contents |
|---------------------|---------|
| `database.sql.gz` | Full PostgreSQL dump (all dashboards, datasources, users, charts) |
| `superset_data.tar.gz` | Superset data volume (uploaded files, thumbnails, exports) |
| `superset_config.py` | Python application configuration |
| `superset_.env`, `database_.env`, etc. | Environment variable files |
| `branding/` | Logo and branding assets |

Output is a single timestamped archive: `backups/backup_YYYYMMDD_HHMMSS.tar.gz`.

---

### Run a backup

**Windows (PowerShell):**

```powershell
.\Backup-Data.ps1
```

**Linux / Mac:**

```bash
bash backup.sh
```

**Via Makefile (Linux/Mac):**

```bash
make backup-all          # Full backup (database + volumes + config)
make backup              # Database-only backup → database/backups/
```

The script auto-detects whether you are running the local stack (`eaohp-local-*`) or the production stack (`superset_app`, `postgres-db`) and connects to the correct containers.

**Example output:**

```
========================================
 EAOHP Backup — Fri Jun  6 14:23:00 2026
 Output: ./backups/backup_20260606_142300.tar.gz
========================================

[1/3] Backing up PostgreSQL (superset)...
      4.2M  database.sql.gz

[2/3] Backing up Superset data volume...
      1.1M  superset_data.tar.gz

[3/3] Backing up config files...
      superset/.env
      database/.env

========================================
 Done: ./backups/backup_20260606_142300.tar.gz
 Size: 5.4M
========================================
```

---

### Restore from backup

> **Warning:** Restore drops and recreates the `superset` database. All current data is overwritten. The script asks for confirmation before proceeding.

**Prerequisites:** The stack must be **running** before you restore. Start it first if needed.

**Windows (PowerShell):**

```powershell
.\Backup-Data.ps1 -Restore -From .\backups\backup_20260606_142300.tar.gz
```

**Linux / Mac:**

```bash
bash restore.sh backups/backup_20260606_142300.tar.gz
```

**Via Makefile (Linux/Mac):**

```bash
make restore-all FILE=backups/backup_20260606_142300.tar.gz
```

**After restore, restart the stack:**

```powershell
# Windows
.\setup-local.ps1 -Down
.\setup-local.ps1
```

```bash
# Linux/Mac — production
make restart

# Linux/Mac — local
make local-down && make local-up
```

**To see available backups before restoring:**

```powershell
# Windows — lists available archives with date and size
.\Backup-Data.ps1 -Restore
```

```bash
# Linux/Mac
ls -lht backups/*.tar.gz
```

---

### Automated (scheduled) backups

The backup scripts are designed to run unattended. Add a cron job on the server:

```bash
# Edit crontab
crontab -e
```

```cron
# Daily full backup at 02:00
0 2 * * * cd /opt/EAOHP && bash backup.sh >> /var/log/eaohp-backup.log 2>&1

# Weekly cleanup — keep only the last 14 archives
0 3 * * 0 find /opt/EAOHP/backups -name "*.tar.gz" -mtime +14 -delete
```

On Windows Server, use Task Scheduler to run:

```powershell
powershell.exe -NonInteractive -File D:\Dev\EAOHP\Backup-Data.ps1
```

To download a backup from the server to your local machine:

```bash
scp user@your-server:/opt/EAOHP/backups/backup_20260606_142300.tar.gz ./
```

---

### Safety rules

Follow these rules to avoid data loss:

1. **Always start the stack before restoring.** The restore script connects to running containers. If no containers are found it will abort.
2. **Never restore over a live production instance without a fresh backup first.** Run `bash backup.sh` (or `.\Backup-Data.ps1`) immediately before any restore so you can roll back if needed.
3. **Test restores on the local stack.** Use `make local-up` to bring up a clean local environment and verify the archive restores cleanly before touching production.
4. **Store backups off the server.** The `backups/` directory is excluded from git (`.gitignore`). Copy archives to S3, a NAS, or another machine regularly.
5. **Never commit `.env` files.** They are in `.gitignore`. Keep secrets out of version control.
6. **`-Destroy` / `make local-destroy` is irreversible.** These commands delete Docker volumes. Only use them to fully reset a local environment.

---

## Directory Structure

```
EAOHP/
├── Makefile                  # All-in-one orchestration (Linux/Mac)
├── setup-local.ps1           # Local dev launcher (Windows)
├── backup.sh                 # Full backup script (Linux/Mac)
├── restore.sh                # Full restore script (Linux/Mac)
├── Backup-Data.ps1           # Backup + restore script (Windows)
│
├── database/                 # PostgreSQL 15 + Redis 7
│   ├── docker-compose.yml
│   ├── .env.example
│   └── backup.sh             # Database-only backup
│
├── traefik/                  # Traefik 3 reverse proxy + Let's Encrypt TLS
│   ├── docker-compose.yml
│   ├── traefik-dynamic.yml
│   └── .env.example
│
├── superset/                 # Apache Superset 6.1.0
│   ├── docker-compose-traefik-external.yml
│   ├── superset_config.py
│   └── .env.example
│
├── local/                    # All-in-one local dev stack
│   ├── docker-compose.yml
│   └── .env.example
│
├── komodo/                   # Komodo container management
│   ├── docker-compose.yml
│   └── .env.example
│
└── backups/                  # Created at runtime — gitignored
```
