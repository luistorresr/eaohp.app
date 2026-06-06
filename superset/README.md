# Apache Superset Installation Package

This folder contains everything you need to deploy **Apache Superset** to your server. Superset is an open-source data visualization and BI platform.

## 📁 What's Included

```
superset/
├── 🐳 Traefik Setup (Recommended for Production)
│   ├── docker-compose-traefik.yml      ← Docker Compose with Traefik
│   ├── TRAEFIK_QUICK_START.md          ← 5-minute quick start
│   ├── TRAEFIK_SETUP.md                ← Comprehensive Traefik guide
│   ├── traefik_setup.sh                ← Automated setup script
│   └── traefik/                        ← Traefik configuration
│       ├── traefik-dynamic.yml
│       ├── acme.json                   ← Let's Encrypt certificates
│       └── .env.example
│
├── 🔥 Nginx Setup (Traditional)
│   ├── docker-compose-production.yml   ← Docker Compose with Nginx
│   ├── nginx.conf                      ← Nginx configuration
│
├── 🐧 Linux Manual Setup
│   ├── linux_setup.sh                  ← Automated Linux install
│   ├── DEPLOYMENT_GUIDE.md             ← Full deployment guide
│   └── requirements.txt                ← Python dependencies
│
├── 📚 Documentation & Guides
│   ├── README.md                       ← You are here
│   ├── SETUP_GUIDE.md                  ← Installation methods overview
│   ├── REVERSE_PROXY_COMPARISON.md     ← Traefik vs Nginx comparison
│   ├── superset_config.py              ← Configuration template
│   └── .env.example                    ← Environment variables
│
└── venv/                               ← Python virtual environment
```

## ⚡ Quick Start

### Option 1: Docker + Traefik (Recommended - Auto SSL)

**For production with automatic SSL certificates:**

```bash
# 1. Run interactive setup (fastest)
bash traefik_setup.sh eaohp.app systems@eaohp.org

# 2. Start services
docker-compose -f docker-compose-traefik.yml up -d

# 3. Initialize database
docker-compose -f docker-compose-traefik.yml exec superset superset db upgrade
docker-compose -f docker-compose-traefik.yml exec superset superset init

# 4. Access at https://eaohp.app (automatic SSL! 🔒)
```

**Prerequisites:** Docker & Docker Compose + Domain name  
**Setup Time:** ~5 minutes  
**SSL:** Automatic via Let's Encrypt ✅

**Resources:**
- 📖 [TRAEFIK_QUICK_START.md](TRAEFIK_QUICK_START.md) - 2-page quick reference
- 📖 [TRAEFIK_SETUP.md](TRAEFIK_SETUP.md) - Comprehensive guide

---

### Option 2: Docker + Nginx (Traditional)

**For production without automatic SSL (manual Certbot):**

```bash
# 1. Copy .env file and update it
cp .env.example .env
nano .env

# 2. Start services
docker-compose -f docker-compose-production.yml up -d

# 3. Initialize database
docker-compose -f docker-compose-production.yml exec superset superset db upgrade
docker-compose -f docker-compose-production.yml exec superset superset init

# 4. Access at http://localhost:8088
```

**Prerequisites:** Docker & Docker Compose

---

### Option 2: Linux/WSL Manual Installation

```bash
# 1. Install system dependencies
sudo apt update && sudo apt install -y python3 python3-pip postgresql redis-server

# 2. Run setup script
bash linux_setup.sh

# 3. Access at http://localhost:8088
```

**Prerequisites:** Python 3.8+, PostgreSQL, Redis

---

### Option 3: Windows (Not Recommended)

Windows lacks native C compiler, causing build issues. Use **Docker** or **WSL** instead.

---

## 📖 Documentation

| Document | Purpose |
|----------|---------|
| [TRAEFIK_QUICK_START.md](TRAEFIK_QUICK_START.md) | **← Start here** - 5-min Traefik setup |
| [TRAEFIK_SETUP.md](TRAEFIK_SETUP.md) | Complete Traefik guide with advanced options |
| [REVERSE_PROXY_COMPARISON.md](REVERSE_PROXY_COMPARISON.md) | Traefik vs Nginx comparison |
| [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) | Detailed server deployment guide |
| [SETUP_GUIDE.md](SETUP_GUIDE.md) | Installation methods overview |
| [requirements.txt](requirements.txt) | Python package dependencies |
| [.env.example](.env.example) | Configuration template |

---

## 🚀 Deployment Steps

### For Your Server

1. **Transfer files to server:**
   ```powershell
   # On Windows (PowerShell)
   scp -r "d:\Dev\EAOHP\superset" user@server.com:/opt/superset
   ```

2. **SSH into server:**
   ```bash
   ssh user@server.com
   cd /opt/superset
   ```

3. **Choose deployment method:**
   - 🐳 **Docker** → Run: `docker-compose -f docker-compose-production.yml up -d`
   - 🐧 **Linux Manual** → Run: `bash linux_setup.sh`

4. **Initialize database:**
   ```bash
   # Docker
   docker-compose -f docker-compose-production.yml exec superset superset db upgrade

   # Linux manual
   superset db upgrade
   superset init
   ```

5. **Access Superset:**
   - Open: `http://your-server-ip:8088`
   - Login with credentials created in step 4

---

## 🔐 Important Security Notes

⚠️ **Before going to production:**

1. **Change SECRET_KEY** in `.env`
   ```bash
   # Generate random key
   python3 -c "import secrets; print(secrets.token_hex(32))"
   ```

2. **Enable HTTPS** with SSL certificate
   ```bash
   # Use Let's Encrypt with Certbot
   sudo certbot certonly --nginx -d eaohp.app
   ```

3. **Set strong database password**
   ```bash
   # Change from default 'superset'
   ```

4. **Configure firewall**
   ```bash
   sudo ufw allow 80/tcp      # HTTP (for redirect)
   sudo ufw allow 443/tcp     # HTTPS (main access)
   sudo ufw enable
   ```

---

## 📋 Configuration

### Database Connection
Edit `.env`:
```bash
# PostgreSQL (Recommended)
DATABASE_URL=postgresql://user:password@host:5432/superset

# MySQL
DATABASE_URL=mysql+mysqldb://user:password@host:3306/superset

# SQLite (Development only)
DATABASE_URL=sqlite:////tmp/superset.db
```

### Email Alerts
```bash
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_MAIL_FROM=alerts@eaohp.app
SMTP_USER=your-email@gmail.com
SMTP_PASSWORD=your-app-password  # Use app password, not regular password
```

### Redis Cache
```bash
REDIS_HOST=localhost
REDIS_PORT=6379
```

---

## 🆘 Troubleshooting

| Issue | Solution |
|-------|----------|
| Port 8088 already in use | Change port in config or kill process: `lsof -i :8088` |
| Can't connect to database | Check DATABASE_URL and PostgreSQL is running |
| Redis connection error | Verify Redis is running: `redis-cli ping` |
| Import/build errors on Windows | Use Docker or WSL instead of native Windows |
| Out of memory | Reduce Gunicorn workers or increase server RAM |

For more help, see [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md#troubleshooting).

---

## 🔄 Common Commands

```bash
# Docker commands
docker-compose -f docker-compose-production.yml up -d              # Start
docker-compose -f docker-compose-production.yml down               # Stop
docker-compose -f docker-compose-production.yml logs -f superset   # View logs
docker-compose -f docker-compose-production.yml ps                 # Status

# Manual/Linux commands (after source venv/bin/activate)
superset run -h 0.0.0.0 -p 8088                  # Start development
superset db upgrade                              # Migrate database
superset init                                     # Create admin user
superset load-examples                           # Load demo data
superset set-database-uri 'id' 'postgresql:/...' # Add database
```

---

## 📚 Resources

- 🌐 [Official Website](https://superset.apache.org/)
- 📖 [Documentation](https://superset.apache.org/docs/)
- 🐙 [GitHub Repository](https://github.com/apache/superset)
- 🐳 [Docker Hub](https://hub.docker.com/r/apache/superset)
- 💬 [Community Chat](https://superset.apache.org/community)

---

## 🎯 Next Steps

After deployment:

1. ✅ Login to Superset (default: admin/admin)
2. ✅ Change password immediately
3. ✅ Connect your databases (MySQL, PostgreSQL, BigQuery, etc.)
4. ✅ Create dashboards and visualizations
5. ✅ Configure alerts and reports
6. ✅ Set up user roles and permissions
7. ✅ Enable SSL/HTTPS for security
8. ✅ Configure automated backups

---

## 📝 Notes

- **Python Version:** 3.8 - 3.12
- **Superset Version:** 4.0.1+
- **Last Updated:** June 2026
- **Tested On:** Ubuntu 22.04 LTS, Docker, WSL2

---

## ❓ FAQ

**Q: Can I install on Windows directly?**
A: Not recommended due to C compiler dependencies. Use Docker or WSL instead.

**Q: What's the minimum server requirement?**
A: 2GB RAM, 1 CPU core minimum. 4GB+ RAM and 2+ cores recommended for production.

**Q: Do I need PostgreSQL or can I use SQLite?**
A: SQLite works for single-user development. PostgreSQL or MySQL recommended for production.

**Q: How do I backup my dashboards?**
A: Export database backups and Superset metadata directory. See [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md#backup-strategy).

**Q: How do I update Superset?**
A: For Docker: `docker pull apache/superset:latest`. For manual: `pip install --upgrade apache-superset`.

---

**Ready to deploy? Start with [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)** 🚀
