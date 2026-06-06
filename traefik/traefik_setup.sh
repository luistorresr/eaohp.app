#!/bin/bash
# Traefik Setup Script - Separate from Superset
# Usage: bash traefik_setup.sh eaohp.app your-email@domain.com

set -e

echo "=========================================="
echo "Traefik Standalone Setup Script"
echo "=========================================="
echo ""

# Check arguments
if [ $# -lt 2 ]; then
    echo "❌ Usage: bash traefik_setup.sh <domain> <email>"
    echo ""
    echo "Example:"
    echo "  bash traefik_setup.sh example.com admin@example.com"
    echo ""
    exit 1
fi

DOMAIN=$1
EMAIL=$2
SUBDOMAIN_TRAEFIK="traefik.$DOMAIN"

echo "📋 Configuration:"
echo "  Domain: $DOMAIN"
echo "  Traefik Dashboard: https://$SUBDOMAIN_TRAEFIK"
echo "  Let's Encrypt Email: $EMAIL"
echo ""

# Create acme.json with proper permissions if not exists
if [ ! -f "acme.json" ]; then
    echo '{}' > acme.json
    chmod 600 acme.json
    echo "✓ Created acme.json"
else
    echo "✓ acme.json already exists"
fi

# Check if traefik-dynamic.yml exists
if [ ! -f "traefik-dynamic.yml" ]; then
    echo "❌ Error: traefik-dynamic.yml not found"
    echo "Make sure you're in the traefik directory"
    exit 1
fi

echo "✓ traefik-dynamic.yml found"
echo ""

# Generate Traefik dashboard password
echo "🔐 Generate Traefik Dashboard Password"
echo ""
echo "Enter a password for the Traefik dashboard (will be used as 'admin' user):"
read -s DASHBOARD_PASSWORD

# Verify password
echo "Confirm password:"
read -s DASHBOARD_PASSWORD_CONFIRM

if [ "$DASHBOARD_PASSWORD" != "$DASHBOARD_PASSWORD_CONFIRM" ]; then
    echo "❌ Passwords don't match"
    exit 1
fi

# Generate htpasswd hash
echo ""
echo "Generating password hash..."

# Use Python to generate bcrypt hash
HASH=$(python3 << EOF
import base64
import os

def make_bcrypt_hash(password):
    try:
        from passlib.context import CryptContext
        crypt = CryptContext(schemes=["bcrypt"])
        return crypt.hash(password)
    except:
        # Fallback: use basic crypt
        import crypt
        return crypt.crypt(password, crypt.METHOD_SHA512)

hash_val = make_bcrypt_hash("$DASHBOARD_PASSWORD")
# Escape for Docker
hash_val = hash_val.replace('$', '$$')
print(hash_val)
EOF
)

if [ -z "$HASH" ]; then
    echo "❌ Failed to generate password hash"
    echo "Install passlib: pip install passlib"
    exit 1
fi

echo "✓ Password hash generated"
echo ""

# Update docker-compose.yml
echo "📝 Updating docker-compose.yml..."

sed -i "s|eaohp.app|$DOMAIN|g" docker-compose.yml
sed -i "s|proxy.eaohp.app|$SUBDOMAIN_TRAEFIK|g" docker-compose.yml
sed -i "s|systems@eaohp.org|$EMAIL|g" docker-compose.yml
sed -i "s|basicauth.users=admin:\$\$2y\$\$.*|basicauth.users=admin:$HASH|g" docker-compose.yml

echo "✓ Updated domain and email"
echo "✓ Updated dashboard password"
echo ""

# Update .env file
if [ ! -f ".env" ]; then
    echo "📝 Creating .env file..."
    cp .env.example .env
    
    sed -i "s|TRAEFIK_EMAIL=.*|TRAEFIK_EMAIL=$EMAIL|g" .env
    sed -i "s|TRAEFIK_DOMAIN=.*|TRAEFIK_DOMAIN=$SUBDOMAIN_TRAEFIK|g" .env
    
    echo "✓ Created .env"
else
    echo "✓ .env already exists (not overwriting)"
fi

echo ""
echo "=========================================="
echo "✅ Traefik Setup Complete!"
echo "=========================================="
echo ""

echo "🔍 Verification:"
echo "  1. Verify DNS records point to your server:"
echo "     nslookup $DOMAIN"
echo "     nslookup $SUBDOMAIN_TRAEFIK"
echo ""
echo "  2. Verify firewall allows ports 80 and 443"
echo ""

echo "🚀 Next Steps:"
echo ""
echo "  1. Start Traefik:"
echo "     docker-compose up -d"
echo ""
echo "  2. Wait for services to be healthy (1-2 minutes):"
echo "     docker-compose ps"
echo ""
echo "  3. Check logs for certificate generation:"
echo "     docker-compose logs -f traefik | grep acme"
echo ""

echo "📱 Once ready, access:"
echo "  • Traefik Dashboard: https://$SUBDOMAIN_TRAEFIK"
echo "    (Username: admin, Password: [what you entered above])"
echo ""

echo "🔗 To connect Superset:"
echo "  1. In Superset's docker-compose.yml, use:"
echo "     networks:"
echo "       traefik-network:"
echo "         external: true"
echo ""
echo "  2. Add labels to Superset service (see TRAEFIK_WITH_SUPERSET.md)"
echo ""

echo "📚 For more information, see TRAEFIK_STANDALONE_SETUP.md"
echo ""
