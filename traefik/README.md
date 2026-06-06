# Traefik Standalone Installation

Traefik is a modern reverse proxy that automatically manages SSL certificates from Let's Encrypt and intelligently routes traffic to your services.

## 📁 What's Here

```
traefik/
├── docker-compose.yml                 ← Traefik service (this is all you need!)
├── traefik-dynamic.yml                ← Advanced configuration
├── acme.json                          ← Let's Encrypt certificates (auto-generated)
├── .env.example                       ← Environment template
├── traefik_setup.sh                   ← Interactive setup script
└── TRAEFIK_STANDALONE_SETUP.md        ← Full documentation
```

## ✨ What Traefik Does

- 🔒 **Automatic SSL** - Free certificates from Let's Encrypt, auto-renewal
- 🔄 **Service Discovery** - Automatically detects services via Docker labels
- ⚡ **Zero Downtime** - Add/remove services without restarting
- 📊 **Dashboard** - Visual monitoring and metrics
- 🛡️ **Security** - Built-in middleware for headers, compression, auth
- 📈 **Load Balancing** - Distribute traffic across multiple instances
- ⚙️ **Flexible** - Works with Docker, Kubernetes, VMs, and more

## ⚡ Quick Start (2 minutes)

```bash
# Navigate to this folder
cd /opt/traefik

# Interactive setup
bash traefik_setup.sh example.com admin@example.com

# Start Traefik
docker-compose up -d

# Wait 1-2 minutes for certificate generation
docker-compose ps

# Access dashboard
# https://traefik.example.com (login with admin / password)
```

## 🔧 Manual Setup

If the script doesn't work:

```bash
# 1. Edit docker-compose.yml
nano docker-compose.yml
# Find: "eaohp.app" → your domain
# Find: "systems@eaohp.org" → your email

# 2. Generate dashboard password
htpasswd -nb admin your-password
# Copy output and update the basicauth.users line in docker-compose.yml

# 3. Create certificate storage
touch acme.json
chmod 600 acme.json

# 4. Start
docker-compose up -d

# 5. View logs
docker-compose logs -f traefik
```

## 📋 Common Commands

```bash
# Status
docker-compose ps

# Logs
docker-compose logs -f

# Restart
docker-compose restart traefik

# Stop
docker-compose down

# View certificates
docker exec traefik cat /traefik/acme.json | jq '.Certificates[0].domain.main'
```

## 🔗 Connecting Services

Superset and other services connect to this Traefik instance.

**In service's docker-compose.yml:**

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
      - traefik-network  # ← Connect to Traefik
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.myservice.rule=Host(`myservice.example.com`)"
      - "traefik.http.routers.myservice.entrypoints=websecure"
      - "traefik.http.routers.myservice.tls.certresolver=letsencrypt"
```

Then start: `docker-compose up -d`

Traefik automatically detects and routes to it!

## 📊 Access

```
https://proxy.eaohp.app
├─ Login: admin / [password you set]
├─ View all routes
├─ Check certificate status
└─ Monitor metrics
```

## 🔐 Security

- ✅ TLS 1.2+ only
- ✅ Strong ciphers
- ✅ Security headers
- ✅ Dashboard authentication
- ✅ Automatic certificate renewal

## 🆘 Troubleshooting

| Issue | Solution |
|-------|----------|
| Port 80/443 in use | Kill process: `lsof -i :80` then `kill -9 <PID>` |
| Certificate not generating | Check logs: `docker-compose logs traefik \| grep acme` |
| Can't access dashboard | Verify DNS: `nslookup proxy.eaohp.app` |
| Bad permissions on acme.json | Fix: `chmod 600 acme.json` |

## 📚 Documentation

- **Full Setup Guide:** [TRAEFIK_STANDALONE_SETUP.md](TRAEFIK_STANDALONE_SETUP.md)
- **Traefik Official Docs:** https://doc.traefik.io/
- **Superset Integration:** See `/opt/superset/TRAEFIK_WITH_SUPERSET.md`

## 🎯 Next Steps

1. ✅ Setup Traefik here
2. ✅ Verify dashboard is accessible
3. ✅ Setup Superset in separate folder
4. ✅ Connect Superset to traefik-network

---

**Need help?** See [TRAEFIK_STANDALONE_SETUP.md](TRAEFIK_STANDALONE_SETUP.md)

**Ready to connect Superset?** See `/opt/superset/TRAEFIK_WITH_SUPERSET.md`
