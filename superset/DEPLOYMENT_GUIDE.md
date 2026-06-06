# Apache Superset - Server Deployment Guide

This comprehensive guide explains how to deploy Apache Superset to your server. Choose the method that best fits your infrastructure.

## Quick Overview

| Method | Best For | Difficulty | Setup Time |
|--------|----------|-----------|-----------|
| **Docker Compose** | Production servers | Easy | 5-10 min |
| **Linux/WSL Manual** | Dedicated Linux servers | Medium | 15-20 min |
| **Kubernetes** | Large-scale deployments | Hard | 30+ min |

---

## Method 1: Docker Compose (Recommended for Most Users)

### Prerequisites
- Docker installed (https://docs.docker.com/get-docker/)
- Docker Compose installed
- At least 4GB RAM available
- Port 8088 available (or modify docker-compose file)

### Steps

**1. Transfer files to your server:**
```bash
# On your Windows machine (PowerShell)
scp -r "d:\Dev\EAOHP\superset" user@server.com:/opt/superset

# Or use WinSCP/Filezilla for GUI transfer
```

**2. SSH into your server:**
```bash
ssh user@server.com
cd /opt/superset
```

**3. Create .env file:**
```bash
cp .env.example .env

# Edit .env with your configuration
nano .env

# Critical changes:
# - Change SECRET_KEY to a random string
# - Update DATABASE_URL if using external PostgreSQL
# - Set SMTP settings for email alerts
```

**4. Start Superset:**
```bash
# Initialize database on first run
docker-compose -f docker-compose-production.yml exec superset superset db upgrade
docker-compose -f docker-compose-production.yml exec superset superset init

# Start all services
docker-compose -f docker-compose-production.yml up -d
```

**5. Access Superset:**
- Open browser: `http://your-server-ip:8088`
- Default credentials: admin / admin (change after first login!)

**6. Monitor and manage:**
```bash
# View logs
docker-compose -f docker-compose-production.yml logs -f superset

# Stop services
docker-compose -f docker-compose-production.yml down

# Restart specific service
docker-compose -f docker-compose-production.yml restart superset
```

---

## Method 2: Linux Manual Installation

### Prerequisites
- Ubuntu/Debian/CentOS server
- sudo access
- Python 3.8+
- 2GB+ RAM

### Steps

**1. Transfer setup files:**
```bash
# On your Windows machine
scp -r "d:\Dev\EAOHP\superset" user@server.com:/opt/superset
```

**2. SSH into your server and install dependencies:**
```bash
ssh user@server.com
cd /opt/superset

# Install system dependencies (Ubuntu/Debian)
sudo apt update
sudo apt install -y python3 python3-pip python3-venv postgresql postgresql-contrib redis-server

# Start services
sudo systemctl start postgresql
sudo systemctl start redis-server
```

**3. Run automated setup:**
```bash
bash linux_setup.sh

# Answer prompts for:
# - Admin username
# - Admin password
# - Email address
```

**4. Create PostgreSQL database:**
```bash
sudo sudo -u postgres psql

# In PostgreSQL console:
CREATE USER superset WITH PASSWORD 'superset';
CREATE DATABASE superset WITH OWNER superset;
GRANT ALL PRIVILEGES ON DATABASE superset TO superset;
\q
```

**5. Update configuration:**
```bash
# Copy config to Superset home
cp superset_config.py ~/.superset/

# Edit with your settings
nano ~/.superset/superset_config.py
```

**6. Start Superset:**
```bash
source venv/bin/activate
superset run -h 0.0.0.0 -p 8088
```

**7. Setup Supervisor for auto-restart (optional):**
```bash
sudo apt install supervisor

# Create /etc/supervisor/conf.d/superset.conf:
[program:superset]
directory=/opt/superset
user=superset
command=/opt/superset/venv/bin/superset run -h 0.0.0.0 -p 8088
autostart=true
autorestart=true

# Enable
sudo supervisorctl reread
sudo supervisorctl update
sudo supervisorctl start superset
```

---

## Method 3: Using Systemd Service

Create `/etc/systemd/system/superset.service`:

```ini
[Unit]
Description=Apache Superset
After=network.target postgresql.service redis.service

[Service]
Type=simple
User=superset
WorkingDirectory=/opt/superset
ExecStart=/opt/superset/venv/bin/gunicorn \
  --workers 4 \
  --worker-class gevent \
  --bind 0.0.0.0:8088 \
  "superset.app:create_app()"
Restart=always
RestartSec=10

Environment="FLASK_ENV=production"
Environment="DATABASE_URL=postgresql://superset:superset@localhost:5432/superset"

[Install]
WantedBy=multi-user.target
```

Enable and start:
```bash
sudo systemctl daemon-reload
sudo systemctl enable superset
sudo systemctl start superset
sudo systemctl status superset
```

---

## Configuration Details

### Database Connection
Edit `.env` or `superset_config.py`:

**PostgreSQL (Recommended):**
```
DATABASE_URL=postgresql://user:password@host:5432/database
```

**MySQL:**
```
DATABASE_URL=mysql+mysqldb://user:password@host:3306/database
```

**SQLite (Development only):**
```
DATABASE_URL=sqlite:////tmp/superset.db
```

### Cache & Task Queue (Redis)
```
REDIS_URL=redis://host:6379/0
```

### SMTP for Email Alerts
```bash
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_MAIL_FROM=alerts@eaohp.app
SMTP_USER=your-email@gmail.com
SMTP_PASSWORD=your-app-password  # Not regular password!
```

---

## Production Hardening

### 1. Reverse Proxy with Nginx
Use the included `nginx.conf` for:
- SSL/TLS termination
- Load balancing
- Security headers
- Compression

### 2. SSL Certificate
```bash
# Install Certbot
sudo apt install certbot python3-certbot-nginx

# Get certificate (automated)
sudo certbot certonly --nginx -d eaohp.app

# Update nginx.conf with paths
```

### 3. Environment Variables
**Never commit sensitive data!** Use environment variables:
```bash
export SUPERSET_SECRET_KEY="your-random-secret"
export DATABASE_URL="postgresql://..."
```

### 4. Firewall
```bash
sudo ufw allow 8088    # Superset (local only if behind proxy)
sudo ufw allow 80      # HTTP
sudo ufw allow 443     # HTTPS
sudo ufw enable
```

### 5. Backup Strategy
```bash
# Database backup
pg_dump superset > /backups/superset_$(date +%Y%m%d).sql

# Superset data backup
tar -czf /backups/superset_data_$(date +%Y%m%d).tar.gz ~/.superset/

# Setup cron for daily backups
0 2 * * * pg_dump superset > /backups/superset_$(date +\%Y\%m\%d).sql
```

---

## Troubleshooting

### Port already in use
```bash
# Find process using port 8088
lsof -i :8088
# Kill it
kill -9 <PID>
```

### Database connection issues
```bash
# Test PostgreSQL connection
psql -h localhost -U superset -d superset -c "SELECT 1;"
```

### Memory issues
Increase available RAM or scale workers:
```bash
# Reduce workers
gunicorn --workers 2 ...

# Increase swap
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

### Celery worker not processing tasks
```bash
# Check Redis connection
redis-cli ping

# Restart worker
docker-compose -f docker-compose-production.yml restart celery_worker
```

---

## Performance Tuning

### Database
```sql
-- Add indexes for faster queries
CREATE INDEX idx_dashboards_created_on ON dashboards(created_on);
CREATE INDEX idx_charts_created_on ON charts(created_on);

-- Increase connection pool
ALTER SYSTEM SET max_connections = 200;
SELECT pg_reload_conf();
```

### Gunicorn Workers
```bash
# Recommended: (2 x CPU cores) + 1
# For 4 cores: 9 workers
# For 2 cores: 5 workers

gunicorn --workers 9 ...
```

### Cache
- Enable Redis caching for dashboard queries
- Configure TTL appropriately (300s default)

---

## Monitoring & Logging

### Check Status
```bash
# Docker
docker-compose -f docker-compose-production.yml ps

# Systemd
sudo systemctl status superset

# Manual
ps aux | grep superset
```

### View Logs
```bash
# Docker
docker-compose -f docker-compose-production.yml logs -f superset

# Systemd
sudo journalctl -u superset -f

# File
tail -f /var/log/superset/superset.log
```

### Monitor Resources
```bash
# CPU & Memory
top

# Disk usage
df -h
du -sh /opt/superset

# Network
netstat -tulpn | grep 8088
```

---

## Next Steps After Deployment

1. ✅ Change admin password
2. ✅ Add data sources (databases)
3. ✅ Create dashboards
4. ✅ Configure email alerts
5. ✅ Setup user roles and permissions
6. ✅ Enable HTTPS
7. ✅ Setup backups
8. ✅ Configure monitoring

---

## Support & Resources

- **Official Docs:** https://superset.apache.org/
- **GitHub Issues:** https://github.com/apache/superset/issues
- **Community Chat:** https://superset.apache.org/community
- **Docker Hub:** https://hub.docker.com/r/apache/superset

---

## Updating Superset

```bash
# Docker
docker-compose -f docker-compose-production.yml pull
docker-compose -f docker-compose-production.yml up -d

# Manual installation
source venv/bin/activate
pip install --upgrade apache-superset
superset db upgrade
sudo systemctl restart superset
```

---

**Last Updated:** 2026-06-06
**Superset Version:** 4.0.1+
