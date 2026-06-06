# Centralized Database Architecture

## Overview

Your deployment now consists of **three separate folders** that communicate via Docker networks:

```
/opt/database/       ← PostgreSQL + Redis (CENTRALIZED)
/opt/traefik/        ← Reverse proxy + SSL
/opt/superset/       ← Superset application
```

## Network Communication

```
┌─────────────────────────────────────────────────────────────┐
│                  traefik-network (external)                  │
│  ┌────────────────────────────────────────────────────────┐  │
│  │  Traefik (reverse proxy, SSL, load balancer)          │  │
│  └────────────────────────────────────────────────────────┘  │
│                           ↓                                   │
│                    Port 80 / 443                              │
│                           ↓                                   │
│  ┌────────────────────────────────────────────────────────┐  │
│  │  Superset (gunicorn on 8088)                           │  │
│  │  ├─ superset_app                                       │  │
│  │  ├─ celery_worker                                      │  │
│  │  └─ celery_beat                                        │  │
│  └────────────────────────────────────────────────────────┘  │
│                           ↓                                   │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│              shared-network (external)                       │
│  ┌────────────────────────────────────────────────────────┐  │
│  │  PostgreSQL 15 (port 5432)                             │  │
│  └────────────────────────────────────────────────────────┘  │
│                                                               │
│  ┌────────────────────────────────────────────────────────┐  │
│  │  Redis 7 (port 6379)                                   │  │
│  └────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
```

## Deployment Order

### 1. Start Centralized Database

```bash
cd /opt/database
docker-compose up -d
```

**Verify:**
```bash
docker-compose logs
docker ps | grep postgres
docker ps | grep redis
```

### 2. Start Traefik

```bash
cd /opt/traefik
bash traefik_setup.sh eaohp.app systems@eaohp.org
docker-compose up -d
```

**Verify:**
```bash
docker-compose logs
docker ps | grep traefik
```

### 3. Start Superset

```bash
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml up -d
```

**Initialize Database:**
```bash
docker-compose -f docker-compose-traefik-external.yml exec superset superset db upgrade
docker-compose -f docker-compose-traefik-external.yml exec superset superset init
```

**Verify:**
```bash
docker-compose -f docker-compose-traefik-external.yml logs -f
docker ps | grep superset
```

## Network Configuration Details

### Database Network (shared-network)

Created in `/opt/database/docker-compose.yml`:

```yaml
networks:
  shared-network:
    driver: bridge
```

All services that need database/redis access must connect to this network:
- PostgreSQL: `postgres:5432`
- Redis: `redis:6379`

### Traefik Network (traefik-network)

Created in `/opt/traefik/docker-compose.yml`:

```yaml
networks:
  traefik-network:
    driver: bridge
```

All services that need external routing connect here:
- Only Superset (for web access via Traefik)

### Superset Connections

The Superset docker-compose connects to BOTH networks:

```yaml
networks:
  - shared-network      # ← Database access
  - traefik-network     # ← External routing
```

This allows:
- Superset → PostgreSQL connection
- Superset → Redis connection
- Traefik → Superset routing

## Troubleshooting

### PostgreSQL Connection Error

**Error:** `can't connect to postgres on postgres:5432`

**Solution:**
1. Verify database is running: `docker ps | grep postgres`
2. Check database network: `docker network ls | grep shared`
3. Verify Superset sees shared-network: `docker inspect superset_app | grep -A 5 Networks`

### Redis Connection Error

**Error:** `redis.ConnectionError: Connection refused`

**Solution:**
1. Check Redis status: `docker exec redis-cache redis-cli ping`
2. Verify Redis is on shared-network: `docker inspect redis-cache | grep -A 5 Networks`

### Network Not Found

**Error:** `network shared-network not found`

**Solution:**
```bash
# Database must be running first
cd /opt/database
docker-compose up -d

# Then Superset can connect
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml up -d
```

## Scaling Services

### Add More Superset Workers

In `/opt/superset/docker-compose-traefik-external.yml`, modify Superset service:

```yaml
command: gunicorn \
  --workers 8 \          # ← Increase from 4
  --worker-class gevent \
  --bind 0.0.0.0:8088 \
  "superset.app:create_app()"
```

Then restart:
```bash
docker-compose -f docker-compose-traefik-external.yml up -d
```

### Add More Celery Workers

Create another celery worker service:

```yaml
  celery_worker_2:
    image: apache/superset:latest
    container_name: superset_worker_2
    command: celery --app superset.tasks.celery_app:app worker --loglevel info -c 4
    # ... same environment and networks as celery_worker
    networks:
      - shared-network
```

## Backup & Restore

### Backup Database

```bash
docker exec postgres-db pg_dump -U superset superset > backup_$(date +%Y%m%d_%H%M%S).sql
```

### Restore Database

```bash
docker exec -i postgres-db psql -U superset superset < backup_20260606_120000.sql
```

### Backup Redis

```bash
docker exec redis-cache redis-cli BGSAVE
docker cp redis-cache:/data/dump.rdb ./redis_backup_$(date +%Y%m%d_%H%M%S).rdb
```

## Environment Variables

Edit `/opt/database/.env` to change credentials:

```bash
POSTGRES_USER=superset
POSTGRES_PASSWORD=superset
POSTGRES_DB=superset
```

**WARNING:** Change these BEFORE first startup. Changing after startup requires:
1. Stop services
2. Delete volumes (DELETES DATA!)
3. Update `.env`
4. Restart

## Production Checklist

- [ ] PostgreSQL credentials changed from default
- [ ] Superset SECRET_KEY changed from default
- [ ] Domain configured in Traefik
- [ ] SSL certificates issued (check `/opt/traefik/acme.json`)
- [ ] Database backups scheduled
- [ ] Logs monitored (check with `docker-compose logs`)
- [ ] Redis persistence verified (`appendonly yes` in config)
- [ ] Celery workers running properly (`docker ps | grep worker`)

## Quick Commands

```bash
# Check all services status
cd /opt/database && docker-compose ps && cd /opt/traefik && docker-compose ps && cd /opt/superset && docker-compose -f docker-compose-traefik-external.yml ps

# Stop everything
cd /opt/database && docker-compose down && cd /opt/traefik && docker-compose down && cd /opt/superset && docker-compose -f docker-compose-traefik-external.yml down

# View all logs
docker-compose logs -f --all-services 2>/dev/null || echo "Use: docker logs <container>"

# Clean up everything (WARNING: deletes data!)
cd /opt && docker-compose -f database/docker-compose.yml down -v && docker-compose -f traefik/docker-compose.yml down -v && docker-compose -f superset/docker-compose-traefik-external.yml down -v
```
