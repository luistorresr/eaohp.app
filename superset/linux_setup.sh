#!/bin/bash
# Apache Superset automated setup script for Linux/WSL
# Run this script on your Linux server to install Superset

set -e

echo "========================================="
echo "Apache Superset Setup for Linux/WSL"
echo "========================================="

# Check if Python 3.8+ is installed
if ! command -v python3 &> /dev/null; then
    echo "ERROR: Python 3 is not installed"
    exit 1
fi

PYTHON_VERSION=$(python3 --version | cut -d' ' -f2 | cut -d'.' -f1,2)
echo "✓ Python version: $PYTHON_VERSION"

# Create virtual environment
echo ""
echo "Creating Python virtual environment..."
if [ ! -d "venv" ]; then
    python3 -m venv venv
    echo "✓ Virtual environment created"
else
    echo "✓ Virtual environment already exists"
fi

# Activate virtual environment
source venv/bin/activate
echo "✓ Virtual environment activated"

# Upgrade pip
echo ""
echo "Upgrading pip..."
pip install --upgrade pip setuptools wheel

# Install Superset and dependencies
echo ""
echo "Installing Apache Superset..."
pip install -r requirements.txt

# Create Superset application folder
echo ""
echo "Setting up Superset directories..."
mkdir -p /var/lib/superset
mkdir -p /var/log/superset

# Initialize Superset database
echo ""
echo "Initializing Superset database..."
superset db upgrade

# Create admin user (interactive)
echo ""
echo "Creating admin user..."
superset init

echo ""
echo "========================================="
echo "✓ Superset setup complete!"
echo "========================================="
echo ""
echo "Start Superset with:"
echo "  source venv/bin/activate"
echo "  superset run -h 0.0.0.0 -p 8088"
echo ""
echo "Access at: http://localhost:8088"
echo ""
