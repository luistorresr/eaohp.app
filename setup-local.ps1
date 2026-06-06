#Requires -Version 5.1
<#
.SYNOPSIS
    Sets up and starts the local Superset development stack.
.DESCRIPTION
    Creates local.env, starts all containers, runs DB migrations,
    and creates an admin user. Access Superset at http://localhost:8088.
.PARAMETER Down
    Stop and remove all local containers (keeps volumes/data).
.PARAMETER Destroy
    Stop containers and delete all local volumes (wipes all data).
.PARAMETER Logs
    Tail logs from all local containers.
.PARAMETER Status
    Show container status.
#>
param(
    [switch]$Down,
    [switch]$Destroy,
    [switch]$Logs,
    [switch]$Status
)

$ComposeFile = "local/docker-compose.yml"
$EnvFile     = "local/.env"
$EnvExample  = "local/.env.example"

function Invoke-Compose {
    docker compose -f $ComposeFile --env-file $EnvFile @args
}

# ---------------------------------------------------------------------------
# Side commands
# ---------------------------------------------------------------------------

if ($Down) {
    Write-Host "Stopping local stack..."
    Invoke-Compose down
    exit 0
}

if ($Destroy) {
    $confirm = Read-Host "This will DELETE all local data (volumes). Type 'yes' to confirm"
    if ($confirm -ne 'yes') { Write-Host "Aborted."; exit 1 }
    Invoke-Compose down -v
    exit 0
}

if ($Logs) {
    Invoke-Compose logs -f
    exit 0
}

if ($Status) {
    Invoke-Compose ps
    exit 0
}

# ---------------------------------------------------------------------------
# First-time setup
# ---------------------------------------------------------------------------

Write-Host ""
Write-Host "=== EAOHP Local Setup ===" -ForegroundColor Cyan
Write-Host ""

# Check Docker is running
try {
    docker info 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw }
} catch {
    Write-Host "ERROR: Docker is not running. Start Docker Desktop and try again." -ForegroundColor Red
    exit 1
}

# Create local.env if it doesn't exist
if (-not (Test-Path $EnvFile)) {
    Copy-Item $EnvExample $EnvFile
    Write-Host "Created $EnvFile from $EnvExample" -ForegroundColor Green
} else {
    Write-Host "$EnvFile already exists, skipping copy." -ForegroundColor Yellow
}

# Start containers
Write-Host ""
Write-Host "Starting containers (building image if needed)..." -ForegroundColor Cyan
Invoke-Compose up -d --build
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: docker compose up failed." -ForegroundColor Red
    exit 1
}

# Wait for Superset to be healthy
Write-Host ""
Write-Host "Waiting for Superset to be healthy (up to 3 minutes)..." -ForegroundColor Cyan
$maxWait  = 180
$interval = 10
$elapsed  = 0
$healthy  = $false
$fmt      = '{{.State.Health.Status}}'

while ($elapsed -lt $maxWait) {
    $state = docker inspect --format $fmt eaohp-local-superset 2>$null
    if ($state -eq "healthy") {
        $healthy = $true
        break
    }
    Write-Host "  [$elapsed s] Status: $state - waiting..." -ForegroundColor DarkGray
    Start-Sleep -Seconds $interval
    $elapsed += $interval
}

if (-not $healthy) {
    Write-Host ""
    Write-Host "ERROR: Superset did not become healthy in time." -ForegroundColor Red
    Write-Host "Check logs with: .\setup-local.ps1 -Logs" -ForegroundColor Yellow
    exit 1
}

Write-Host "  Superset is healthy." -ForegroundColor Green

# Run DB migrations and init
# Use Python directly: the CLI "superset db upgrade" only follows one alembic
# head and misses tables (e.g. "themes") added on secondary heads in 6.x.
Write-Host ""
Write-Host "Running database migrations..." -ForegroundColor Cyan
$migCmd = "from superset import create_app; from flask_migrate import upgrade; app = create_app(); ctx = app.app_context(); ctx.__enter__(); upgrade(); ctx.__exit__(None,None,None)"
docker exec eaohp-local-superset python3 -c $migCmd
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: DB migration failed." -ForegroundColor Red
    exit 1
}

Write-Host "Initialising roles and permissions..." -ForegroundColor Cyan
docker exec eaohp-local-superset superset init
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: superset init failed." -ForegroundColor Red
    exit 1
}

# Create admin user (fails harmlessly if user already exists)
Write-Host "Creating admin user (admin / admin)..." -ForegroundColor Cyan
docker exec eaohp-local-superset superset fab create-admin `
    --username admin `
    --firstname Admin `
    --lastname User `
    --email admin@localhost `
    --password admin 2>&1 | Out-Null

# Done
Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  Superset is ready!" -ForegroundColor Green
Write-Host "  URL:      http://localhost:8088"       -ForegroundColor Green
Write-Host "  Username: admin"                        -ForegroundColor Green
Write-Host "  Password: admin"                        -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "Other commands:"
Write-Host "  .\setup-local.ps1 -Logs     # tail logs"
Write-Host "  .\setup-local.ps1 -Status   # container status"
Write-Host "  .\setup-local.ps1 -Down     # stop containers"
Write-Host "  .\setup-local.ps1 -Destroy  # stop + wipe data"
Write-Host ""
