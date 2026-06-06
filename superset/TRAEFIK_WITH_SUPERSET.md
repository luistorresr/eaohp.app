# Superset with External Traefik Setup

This guide explains how to run Superset with Traefik installed in a **separate folder** for cleaner organization.

## 📁 Folder Structure

```
/opt/
├── traefik/                                 ← Traefik (reverse proxy + SSL)
│   ├── docker-compose.yml                  ← Traefik only
│   ├── traefik-dynamic.yml
│   ├── acme.json
│   └── TRAEFIK_STANDALONE_SETUP.md
│
└── superset/                                ← Superset services
    ├── docker-compose-traefik-external.yml ← This file (uses external Traefik)
    ├── superset_config.py
    └── README.md
```

## ✨ Benefits of Separate Setup

✅ **Clear separation** - Traefik manages routing, Superset manages data  
✅ **Easy scaling** - Add more services without touching Traefik config  
✅ **Independent updates** - Update Traefik or Superset separately  
✅ **Cleaner organization** - Each service has its own folder  
✅ **Reusable** - Use same Traefik for multiple applications  

## ⚡ Quick Start (3 steps)

### Step 1: Start Traefik (first time only)

```bash
# Navigate to Traefik folder
cd /opt/traefik

# Setup Traefik (interactive)
bash traefik_setup.sh eaohp.app systems@eaohp.org

# Start Traefik
docker-compose up -d

# Verify it's running
docker-compose ps

# Wait 1-2 minutes for Let's Encrypt certificate
```

### Step 2: Configure Superset

```bash
# Navigate to Superset folder
cd /opt/superset

# Edit the docker-compose file
nano docker-compose-traefik-external.yml

# Find and replace:
# - "eaohp.app" → your actual domain
# - "eaohp.app" → your Superset domain
```

### Step 3: Start Superset

```bash
# From /opt/superset folder
docker-compose -f docker-compose-traefik-external.yml up -d

# Wait for services to initialize
docker-compose -f docker-compose-traefik-external.yml ps

# Initialize database
docker-compose -f docker-compose-traefik-external.yml exec superset superset db upgrade

# Create admin user
docker-compose -f docker-compose-traefik-external.yml exec superset superset init
```

## 🎯 Verification

### Check Traefik Status

```bash
cd /opt/traefik
docker-compose ps
```

Should show: `traefik` container running

### Check Superset Status

```bash
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml ps
```

Should show: `postgres`, `redis`, `superset`, `celery_worker`, `celery_beat` running

### Check Network Connection

```bash
# Verify Superset is connected to Traefik network
docker network inspect traefik-network | grep superset

# Should show superset_app container listed
```

### Access Services

```bash
# Traefik Dashboard
https://proxy.eaohp.app
# Login: admin / [password you set]

# Superset
https://eaohp.app
# Login: admin / [password you created]
```

## 📋 Key Configuration Details

### Network Connection

Superset connects to Traefik via external network:

```yaml
networks:
  superset-network:
    driver: bridge  # Internal network
  
  traefik-network:
    external: true  # ← External network from traefik folder
    name: traefik-network
```

### Service Labels

Labels tell Traefik how to route to Superset:

```yaml
labels:
  - "traefik.enable=true"  # Enable Traefik routing
  - "traefik.http.routers.superset.rule=Host(`eaohp.app`)"
  - "traefik.http.routers.superset.tls.certresolver=letsencrypt"  # Use Let's Encrypt
```

### Port Mapping

- **Port 8088** is Superset's internal port (not exposed to host)
- **Traefik** listens on 80/443 and forwards to port 8088
- Direct access to port 8088 not available (good for security!)

## 🔧 Common Tasks

### Update Domain

```bash
# In /opt/superset
nano docker-compose-traefik-external.yml

# Find and replace:
# - eaohp.app → superset.mynewdomain.com

# Restart
docker-compose -f docker-compose-traefik-external.yml restart superset
```

### View Logs

```bash
# Superset logs
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml logs -f superset

# Celery logs
docker-compose -f docker-compose-traefik-external.yml logs -f celery_worker

# Traefik logs (from traefik folder)
cd /opt/traefik
docker-compose logs -f traefik | grep -E "superset|acme"
```

### Restart Services

```bash
# Restart just Superset
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml restart superset

# Restart all Superset services
docker-compose -f docker-compose-traefik-external.yml restart

# Traefik (from traefik folder) - only if needed
cd /opt/traefik
docker-compose restart traefik
```

### Database Backup

```bash
# Backup
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml exec postgres \
  pg_dump -U superset superset > backup_$(date +%Y%m%d).sql

# Restore
docker-compose -f docker-compose-traefik-external.yml exec -T postgres \
  psql -U superset superset < backup.sql
```

### Stop/Start

```bash
# Start Superset
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml up -d

# Stop Superset (Traefik keeps running)
docker-compose -f docker-compose-traefik-external.yml down

# Start just Traefik
cd /opt/traefik
docker-compose up -d

# Stop Traefik (warning: stops all services behind it)
docker-compose down
```

## 🆘 Troubleshooting

### Superset shows "Bad Gateway"

**Issue:** Service not healthy or can't reach Traefik network

```bash
# Check status
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml ps

# Check network connection
docker network inspect traefik-network | grep superset

# Restart
docker-compose -f docker-compose-traefik-external.yml restart superset
```

### Can't Access via HTTPS

**Issue:** SSL certificate not ready or domain not pointing to server

```bash
# Check Traefik certificate status
cd /opt/traefik
docker-compose logs traefik | grep -E "acme|challenge"

# Verify DNS
nslookup eaohp.app

# Test HTTP redirect
curl -I http://eaohp.app  # Should redirect to HTTPS
```

### Services Not Communicating

**Issue:** Network not properly configured

```bash
# Check if traefik-network exists
docker network ls | grep traefik-network

# Inspect network
docker network inspect traefik-network

# Check labels
docker inspect superset_app | grep traefik

# Verify external network in docker-compose
grep -A 3 "traefik-network:" docker-compose-traefik-external.yml
```

### Traefik Not Starting

**Issue:** Port 80/443 in use or permission issue

```bash
# Check ports
lsof -i :80
lsof -i :443

# Check permissions on acme.json
ls -la /opt/traefik/acme.json

# Fix permissions
chmod 600 /opt/traefik/acme.json

# Try starting
cd /opt/traefik
docker-compose up -d
```

## 📚 File Reference

| File | Purpose |
|------|---------|
| `docker-compose-traefik-external.yml` | Superset with external Traefik |
| `superset_config.py` | Superset configuration |
| `.env.example` | Environment variables template |
| `README.md` | Main documentation |

## 🔗 Related Documentation

**In Traefik folder:**
- `TRAEFIK_STANDALONE_SETUP.md` - How to setup Traefik
- `traefik-dynamic.yml` - Advanced Traefik configuration

**In Superset folder:**
- `DEPLOYMENT_GUIDE.md` - Comprehensive deployment
- `REVERSE_PROXY_COMPARISON.md` - Traefik vs Nginx

## 📞 Support

- **Traefik Docs:** https://doc.traefik.io/
- **Superset Docs:** https://superset.apache.org/
- **Docker Compose:** https://docs.docker.com/compose/
- **Docker Networks:** https://docs.docker.com/network/

## 🎯 Next Steps

1. ✅ Setup Traefik in `/opt/traefik`
2. ✅ Setup Superset in `/opt/superset`
3. ✅ Verify both are running
4. ✅ Access Superset at https://eaohp.app
5. ✅ Create dashboards and connect data sources

---

**Version:** 1.0  
**Created:** 2026-06-06  
**Traefik:** 3.0+  
**Superset:** 4.0.1+
