# Apache Superset Installation Guide

This folder contains Apache Superset setup files for server deployment. Due to dependency complexities on Windows, Superset is best deployed on **Linux** servers or via **Docker**.

## Recommended Installation Methods

### Option 1: Docker (Easiest for Production)
Docker handles all dependencies automatically.

```bash
# Clone Superset repository
git clone https://github.com/apache/superset.git
cd superset

# Start with Docker Compose
docker-compose -f docker-compose.yml up
```

**Advantages:**
- No dependency conflicts
- Consistent environment across servers
- Easy scaling

### Option 2: Linux Server (Recommended for Dedicated Servers)
Follow the Linux-specific installation guide.

### Option 3: WSL on Windows (Development/Testing)
Windows Subsystem for Linux provides a Linux environment on Windows.

```bash
# WSL Command
wsl
# Then follow Linux server instructions
```

## Prerequisites

- **For Linux/WSL:**
  - Python 3.8+
  - PostgreSQL (or MySQL/SQLite)
  - Redis (for Celery task queue)
  - Node.js (for frontend build)

- **For Docker:**
  - Docker & Docker Compose installed

## Files in This Folder

- `SETUP_GUIDE.md` - This file
- `linux_setup.sh` - Automated Linux installation script
- `docker-compose-production.yml` - Production Docker setup
- `superset_config.py` - Superset configuration template
- `requirements.txt` - Python dependencies for Linux
- `venv/` - Python virtual environment (use on Linux only)

## Quick Start (Linux/WSL)

```bash
# Run the setup script
bash linux_setup.sh

# Or manually:
cd d:/Dev/EAOHP/superset
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
superset db upgrade
superset init
superset run -p 8088
```

## Database Configuration

Edit `superset_config.py` and set your database connection:

```python
SQLALCHEMY_DATABASE_URI = 'postgresql://user:password@localhost:5432/superset'
SQLALCHEMY_EXAMPLES_URI = 'postgresql://user:password@localhost:5432/superset_examples'
```

## For Server Deployment

1. **Clone this folder to your server:**
   ```bash
   scp -r d:\Dev\EAOHP\superset user@server:/opt/superset
   ```

2. **SSH into your server and run:**
   ```bash
   cd /opt/superset
   bash linux_setup.sh
   ```

3. **Start Superset:**
   ```bash
   source venv/bin/activate
   superset run -h 0.0.0.0 -p 8088
   ```

## Next Steps

- Configure PostgreSQL database
- Set admin credentials with `superset init`
- Connect your data sources
- Build dashboards and charts

For more info: https://superset.apache.org/
