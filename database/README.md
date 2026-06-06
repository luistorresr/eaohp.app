# Centralized Database Service

This folder contains the shared PostgreSQL and Redis services used by Superset and other applications.

## Quick Start

```bash
cd /opt/database
docker-compose up -d
```

## Services

- **PostgreSQL 15**: Default credentials `superset:superset`, database `superset`
- **Redis 7**: Cache and message broker on port 6379

## Configuration

Copy `.env.example` to `.env` and customize:

```bash
cp .env.example .env
```

Edit `.env` to change:
- `POSTGRES_USER`
- `POSTGRES_PASSWORD`
- `POSTGRES_DB`

## Network

Services communicate via `shared-network`. Superset and other services should connect to:
- **PostgreSQL**: `postgres:5432`
- **Redis**: `redis:6379`

## Common Commands

```bash
# View logs
docker-compose logs -f

# Stop services
docker-compose down

# Stop and remove volumes (WARNING: deletes data!)
docker-compose down -v

# Backup PostgreSQL
docker exec postgres-db pg_dump -U superset superset > backup.sql

# Restore PostgreSQL
docker exec -i postgres-db psql -U superset superset < backup.sql
```

## Health Check

```bash
# Check PostgreSQL
docker exec postgres-db pg_isready -U superset

# Check Redis
docker exec redis-cache redis-cli ping
```
