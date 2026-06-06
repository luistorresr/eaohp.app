# Traefik + Superset Separate Folders - Quick Start

This guide walks through setting up **Traefik and Superset in separate folders** for clean organization.

## 📁 Folder Layout

```
/opt/
├── traefik/                                    ← Reverse proxy (ports 80, 443)
│   ├── docker-compose.yml                     
│   ├── traefik-dynamic.yml
│   ├── acme.json
│   ├── .env.example
│   ├── traefik_setup.sh
│   └── README.md
│
└── superset/                                   ← BI Platform (internal port 8088)
    ├── docker-compose-traefik-external.yml   ← Uses Traefik from other folder
    ├── superset_config.py
    ├── requirements.txt
    ├── TRAEFIK_WITH_SUPERSET.md
    └── README.md
```

## ⚡ 5-Minute Setup

### Step 1: Setup Traefik (Terminal 1)

```bash
# Copy Traefik folder to your server
scp -r d:\Dev\EAOHP\traefik user@server.com:/opt/traefik

# SSH into server
ssh user@server.com

# Navigate to Traefik
cd /opt/traefik

# Run setup (interactive - takes ~1 min)
bash traefik_setup.sh example.com admin@example.com

# Start Traefik
docker-compose up -d

# Verify running
docker-compose ps
# Should show "traefik" running

# Wait for certificate (1-2 minutes)
```

### Step 2: Setup Superset (Terminal 2)

```bash
# In new terminal/tab
ssh user@server.com

# Copy Superset folder
cd /opt
scp -r d:\Dev\EAOHP\superset user@server.com:/opt/superset

# Navigate to Superset
cd /opt/superset

# Edit docker-compose to set your domain
nano docker-compose-traefik-external.yml

# Find and replace (or use sed):
# - eaohp.app → superset.example.com
# - eaohp.app → example.com

# Or use sed:
sed -i 's/eaohp.app/example.com/g' docker-compose-traefik-external.yml
sed -i 's/eaohp.app/superset.example.com/g' docker-compose-traefik-external.yml

# Start Superset
docker-compose -f docker-compose-traefik-external.yml up -d

# Wait for services to be healthy (1-2 minutes)
docker-compose -f docker-compose-traefik-external.yml ps
```

### Step 3: Initialize Superset (Terminal 2)

```bash
# From /opt/superset folder

# Wait for postgres to be healthy
sleep 10

# Upgrade database
docker-compose -f docker-compose-traefik-external.yml exec superset \
  superset db upgrade

# Create admin user (interactive)
docker-compose -f docker-compose-traefik-external.yml exec superset \
  superset init
```

## 🎯 Verify Everything Works

```bash
# From /opt/traefik
docker-compose ps
# Should show: traefik (running)

# From /opt/superset
docker-compose -f docker-compose-traefik-external.yml ps
# Should show: postgres, redis, superset, celery_worker, celery_beat (all running)

# Check network connection
docker network inspect traefik-network | grep superset
# Should show superset_app in the list

# Check Traefik logs for certificate
docker compose logs -f traefik | grep -E "acme|superset"
# Should show certificate generation and Superset service detected
```

## 🌐 Access Your Services

After 1-2 minutes:

| Service | URL | Login |
|---------|-----|-------|
| **Traefik Dashboard** | https://traefik.example.com | admin / [password] |
| **Superset** | https://superset.example.com | admin / [password] |

## 📊 Expected Output

### Traefik Dashboard

Shows:
- ✅ Routes: traefik@internal, superset
- ✅ Services: traefik (api@internal), superset
- ✅ Certificates: Let's Encrypt certificates for both domains
- ✅ HTTP requests: 200 responses (healthy)

### Superset Login

- Default username: `admin`
- Password: [what you entered during `superset init`]

## 🆘 Troubleshooting

### Superset shows "502 Bad Gateway"

**Problem:** Service not ready or can't reach Traefik network

```bash
# Check Superset status
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml ps

# Check logs
docker-compose -f docker-compose-traefik-external.yml logs superset | tail -20

# Check network
docker network inspect traefik-network | grep superset_app
```

### Can't access Traefik dashboard

**Problem:** Certificate not ready or DNS not pointing to server

```bash
# Check Traefik logs
cd /opt/traefik
docker-compose logs traefik | grep -E "acme|certificate"

# Verify DNS
nslookup traefik.example.com

# Test HTTP (should redirect to HTTPS)
curl -I http://traefik.example.com
```

### Services won't start

**Problem:** Port conflict or configuration error

```bash
# Check ports
lsof -i :80
lsof -i :443

# Check Docker logs
docker-compose logs traefik
docker-compose -f docker-compose-traefik-external.yml logs
```

## 📝 Common Scenarios

### Restarting Services

```bash
# Restart Traefik only (keeps Superset running)
cd /opt/traefik
docker-compose restart traefik

# Restart Superset only (keeps Traefik running)
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml restart superset

# Restart everything
cd /opt/traefik && docker-compose restart
cd /opt/superset && docker-compose -f docker-compose-traefik-external.yml restart
```

### Stopping Everything

```bash
# Stop Superset (Traefik still running)
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml down

# Stop Traefik (all services behind it will be unreachable)
cd /opt/traefik
docker-compose down
```

### Updating Configuration

```bash
# Update Traefik domain
cd /opt/traefik
nano docker-compose.yml
docker-compose restart traefik

# Update Superset domain
cd /opt/superset
nano docker-compose-traefik-external.yml
docker-compose -f docker-compose-traefik-external.yml restart superset
```

### Backup Database

```bash
cd /opt/superset
docker-compose -f docker-compose-traefik-external.yml exec postgres \
  pg_dump -U superset superset > backup_$(date +%Y%m%d).sql

# Check backup
ls -lh backup_*.sql
```

## 📚 Documentation

| Document | Location | Purpose |
|----------|----------|---------|
| Traefik Setup | `/opt/traefik/README.md` | Traefik quick reference |
| Traefik Full | `/opt/traefik/TRAEFIK_STANDALONE_SETUP.md` | Complete Traefik guide |
| Superset + Traefik | `/opt/superset/TRAEFIK_WITH_SUPERSET.md` | Integration guide |
| Superset README | `/opt/superset/README.md` | Superset overview |

## 🔗 Key Files

### Traefik Folder (`/opt/traefik/`)
- `docker-compose.yml` - Main configuration (all you need to run Traefik)
- `traefik-dynamic.yml` - Advanced middleware config
- `acme.json` - Certificate storage (auto-generated)
- `traefik_setup.sh` - Interactive setup script

### Superset Folder (`/opt/superset/`)
- `docker-compose-traefik-external.yml` - Superset + services (connects to Traefik)
- `superset_config.py` - Superset settings
- `.env.example` - Environment variables template

## 🎓 How It Works

```
Internet Traffic (80, 443)
    ↓
    ├─ Traefik (port 80/443)
    │  ├─ Listens for incoming requests
    │  ├─ Matches domain rules
    │  ├─ Handles SSL/TLS encryption
    │  └─ Routes to appropriate service
    │
    ├─→ traefik.example.com → Traefik Dashboard
    └─→ superset.example.com → Superset (port 8088)
```

## 💡 Tips

- **Add more services:** Create docker-compose files in new folders, add `traefik-network` labels
- **Update domains:** Edit docker-compose files and restart services
- **Monitor:** Check Traefik dashboard for real-time metrics
- **Scale:** Run multiple Superset instances, Traefik load balances automatically

## 🚀 Next Steps

1. ✅ Setup complete! Both folders running
2. ✅ Access Traefik dashboard for monitoring
3. ✅ Access Superset and create dashboards
4. ✅ Setup data sources (databases)
5. ✅ Configure alerts and reports
6. ✅ Setup backups (see Backup Database above)

## 📞 Support

- **Traefik:** https://doc.traefik.io/
- **Superset:** https://superset.apache.org/
- **Docker:** https://docs.docker.com/

---

**Version:** 1.0  
**Setup Time:** ~5 minutes  
**Traefik:** 3.0+  
**Superset:** 4.0.1+

**Ready?** Run: `bash traefik_setup.sh eaohp.app systems@eaohp.org`
