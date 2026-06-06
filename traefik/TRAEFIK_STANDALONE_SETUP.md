# Traefik Standalone Setup - Separate Folder

This folder contains **Traefik only** - the reverse proxy and SSL/TLS manager that will be used by Superset and other services.

## 📁 Structure

```
traefik/                          ← Traefik installation (standalone)
├── docker-compose.yml            ← Traefik service only
├── traefik-dynamic.yml           ← Dynamic configuration
├── acme.json                     ← Let's Encrypt certificates
├── .env.example                  ← Environment template
├── traefik_setup.sh              ← Setup script
└── TRAEFIK_STANDALONE_SETUP.md   ← This file
```

## 🎯 Why Separate?

✅ **Clean organization** - Traefik manages all services, lives in one place  
✅ **Easy updates** - Update Traefik independently from Superset  
✅ **Scalability** - Add multiple Superset instances behind same Traefik  
✅ **Clearer structure** - Clear separation of concerns  
✅ **No confusion** - Services kept separate for clarity  

## ⚡ Quick Start

### 1. Setup Traefik

```bash
# Navigate to traefik folder
cd /opt/traefik

# Run interactive setup
bash traefik_setup.sh example.com admin@example.com

# Start Traefik
docker-compose up -d

# Wait 1-2 minutes for services to initialize
docker-compose ps
```

### 2. Setup Superset (in separate folder)

```bash
# In a different terminal/folder
cd /opt/superset

# Copy the Superset docker-compose for Traefik
# (see docker-compose-traefik-external.yml below)

# Start Superset
docker-compose -f docker-compose-traefik-external.yml up -d
```

### 3. Verify

```bash
# From traefik folder, check dashboard
docker-compose logs -f traefik | grep -E "acme|certificate"

# Access:
# - Traefik: https://proxy.eaohp.app
# - Superset: https://eaohp.app
```

## 🔧 Configuration

### Update Domain

Edit `docker-compose.yml`:
- Line with `eaohp.app` → your domain
- `systems@eaohp.org` → your email

**Or use the setup script:**
```bash
bash traefik_setup.sh eaohp.app systems@eaohp.org
```

### Update Dashboard Password

```bash
# Generate new password hash
htpasswd -nb admin yourpassword

# Copy output and update in docker-compose.yml:
# Change: basicauth.users=admin:$$2y$$...
```

## 📋 Command Reference

### Start/Stop

```bash
# Start Traefik
docker-compose up -d

# Stop Traefik (warning: stops all connected services!)
docker-compose down

# View logs
docker-compose logs -f traefik

# Restart
docker-compose restart traefik
```

### Monitoring

```bash
# Status
docker-compose ps

# Certificate details
docker exec traefik cat /traefik/acme.json | jq '.Certificates[0]'

# DNS resolution
nslookup proxy.eaohp.app
nslookup eaohp.app

# Test HTTPS
curl -I https://proxy.eaohp.app
```

### Maintenance

```bash
# View access logs
docker exec traefik cat /var/log/traefik/access.log | tail -20

# View error logs
docker-compose logs --tail=100 traefik

# Update Traefik image
docker-compose pull traefik
docker-compose up -d
```

## 🔗 Connecting Superset (in separate folder)

### Option 1: Use Pre-made Docker Compose for Superset

In `/opt/superset`, use `docker-compose-traefik-external.yml`:

```yaml
version: '3.8'

services:
  postgres:
    # ... PostgreSQL config ...
    networks:
      - superset-network
  
  redis:
    # ... Redis config ...
    networks:
      - superset-network
  
  superset:
    # ... Superset config ...
    networks:
      - superset-network
      - traefik-network  # ← Connect to Traefik network
    labels:
      - "traefik.enable=true"
      - "traefik.http.services.superset.loadbalancer.server.port=8088"
      - "traefik.http.routers.superset.rule=Host(`eaohp.app`)"
      - "traefik.http.routers.superset.entrypoints=websecure"
      - "traefik.http.routers.superset.tls.certresolver=letsencrypt"
      - "traefik.http.routers.superset.middlewares=security-headers,compression"

  # Celery worker
  celery_worker:
    # ... config ...
    networks:
      - superset-network

  # Celery beat
  celery_beat:
    # ... config ...
    networks:
      - superset-network

networks:
  superset-network:
    driver: bridge
  
  traefik-network:
    external: true  # ← Reference Traefik's network from other folder
    name: traefik-network  # ← Must match the network name created by Traefik

volumes:
  postgres_data:
  redis_data:
  superset_data:
```

### Option 2: Manual Setup

If connecting an existing Superset installation:

1. **Ensure Traefik network exists:**
   ```bash
   docker network ls | grep traefik-network
   ```

2. **Add to Superset's docker-compose.yml:**
   ```yaml
   networks:
     superset-network:
       driver: bridge
     traefik-network:
       external: true
       name: traefik-network
   ```

3. **Add to Superset service:**
   ```yaml
   superset:
     networks:
       - superset-network
       - traefik-network
     labels:
       - "traefik.enable=true"
       - "traefik.http.services.superset.loadbalancer.server.port=8088"
       - "traefik.http.routers.superset.rule=Host(`eaohp.app`)"
       - "traefik.http.routers.superset.entrypoints=websecure"
       - "traefik.http.routers.superset.tls.certresolver=letsencrypt"
   ```

4. **Start Superset:**
   ```bash
   cd /opt/superset
   docker-compose up -d
   ```

5. **Verify connection:**
   ```bash
   docker network inspect traefik-network | grep superset
   ```

## 📊 Multi-Service Setup

Once Traefik is running, you can connect multiple services:

```
/opt/traefik/              ← Traefik (port 80, 443)
│
├─ /opt/superset/          ← Superset on traefik-network
├─ /opt/api/               ← API service on traefik-network
├─ /opt/reporting/         ← Reporting service on traefik-network
└─ /opt/monitoring/        ← Monitoring on traefik-network

All routed automatically by Traefik!
```

Each service just needs:
- Connection to `traefik-network` (external)
- Docker labels for Traefik routing

Example for any service:
```yaml
networks:
  service-network:
    driver: bridge
  traefik-network:
    external: true
    name: traefik-network

services:
  myservice:
    networks:
      - service-network
      - traefik-network
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.myservice.rule=Host(`myservice.eaohp.app`)"
      - "traefik.http.routers.myservice.entrypoints=websecure"
      - "traefik.http.routers.myservice.tls.certresolver=letsencrypt"
```

## 🔒 Security

### Firewall

```bash
# Allow HTTPS and HTTP
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp

# Block direct access to services (they're behind Traefik)
sudo ufw default deny incoming
```

### SSL/TLS

- ✅ Automatic via Let's Encrypt
- ✅ Free wildcard support (with DNS challenge)
- ✅ Auto-renewal before expiry
- ✅ Strong ciphers (TLS 1.2+)

### Dashboard

- ✅ Basic authentication required
- ✅ Only admin access
- ⚠️ Change default password

## 🆘 Troubleshooting

### Certificates not generating

```bash
# Check Traefik logs
docker-compose logs traefik | grep -E "acme|challenge"

# Verify DNS
nslookup proxy.eaohp.app
nslookup eaohp.app

# Check firewall port 80 is open
curl http://eaohp.app/.well-known/acme-challenge/test
```

### Service not accessible

```bash
# Verify service is connected to traefik-network
docker network inspect traefik-network

# Check service is running
docker-compose -f docker-compose.yml ps

# Verify labels in service
docker inspect traefik | grep traefik.http
```

### Traefik won't start

```bash
# Check logs
docker-compose logs traefik

# Verify acme.json permissions
ls -la acme.json
chmod 600 acme.json

# Check port 80/443 not in use
lsof -i :80
lsof -i :443
```

### Can't reach dashboard

```bash
# Verify dashboard URL
echo "https://proxy.eaohp.app"

# Check credentials
# Default: admin / [password you set]

# Test connection
curl -I https://proxy.eaohp.app

# Check DNS resolution
nslookup proxy.eaohp.app
```

## 📚 Related Documentation

**In Superset folder:**
- `TRAEFIK_WITH_SUPERSET.md` - How to connect Superset to standalone Traefik

**In Traefik folder:**
- `traefik-dynamic.yml` - Advanced middleware configuration

## 🎯 Next Steps

1. ✅ Setup Traefik here
2. ✅ Verify dashboard accessible
3. ✅ Setup Superset in separate folder
4. ✅ Connect Superset to traefik-network
5. ✅ Access Superset via https://eaohp.app

## 📞 Resources

- **Traefik Docs:** https://doc.traefik.io/
- **Docker Compose:** https://docs.docker.com/compose/
- **Let's Encrypt:** https://letsencrypt.org/
- **Docker Networks:** https://docs.docker.com/network/

---

**Version:** 1.0  
**Created:** 2026-06-06  
**Traefik Version:** 3.0+
