#Requires -Version 5.1
<#
.SYNOPSIS
    Backs up local dev data (PostgreSQL + Superset volume + config).
.DESCRIPTION
    Safe to run while containers are running — no downtime.
    Output goes to .\backups\backup_<timestamp>.tar.gz
.PARAMETER Restore
    Restore from a backup file.
.PARAMETER From
    Path to a backup .tar.gz file (required with -Restore).
.EXAMPLE
    .\Backup-Data.ps1
    .\Backup-Data.ps1 -Restore -From .\backups\backup_20260606_120000.tar.gz
#>
param(
    [switch]$Restore,
    [string]$From = ""
)

$ErrorActionPreference = "Stop"
$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$BackupDir = ".\backups"

# ── Detect running environment ────────────────────────────────────────────────

$RunningContainers = docker ps --format "{{.Names}}" 2>$null
if ($RunningContainers -match "superset_app") {
    $PgContainer      = "postgres-db"
    $SupersetContainer = "superset_app"
} elseif ($RunningContainers -match "eaohp-local-superset") {
    $PgContainer       = "eaohp-local-postgres"
    $SupersetContainer = "eaohp-local-superset"
} else {
    Write-Host "ERROR: No running Superset containers found. Start the stack first." -ForegroundColor Red
    exit 1
}

# ── RESTORE mode ──────────────────────────────────────────────────────────────

if ($Restore) {
    if (-not $From -or -not (Test-Path $From)) {
        Write-Host "ERROR: Provide a valid backup file with -From <path>" -ForegroundColor Red
        Write-Host ""
        Write-Host "Available backups:"
        Get-ChildItem "$BackupDir\*.tar.gz" -ErrorAction SilentlyContinue | Format-Table Name, LastWriteTime, Length
        exit 1
    }

    Write-Host ""
    Write-Host "WARNING: This will overwrite all existing data." -ForegroundColor Yellow
    $confirm = Read-Host "Type 'yes' to continue"
    if ($confirm -ne 'yes') { Write-Host "Aborted."; exit 1 }

    $WorkDir = Join-Path $env:TEMP "eaohp_restore_$Timestamp"
    New-Item -ItemType Directory -Path $WorkDir | Out-Null

    Write-Host "Extracting archive..."
    tar xzf $From -C $WorkDir
    $ExtractedDir = Get-ChildItem $WorkDir -Directory | Select-Object -First 1 -ExpandProperty FullName

    # Restore PostgreSQL
    $DbFile = Join-Path $ExtractedDir "database.sql.gz"
    if (Test-Path $DbFile) {
        Write-Host "[1/3] Restoring PostgreSQL..." -ForegroundColor Cyan
        docker exec $PgContainer psql -U superset -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='superset' AND pid <> pg_backend_pid();" postgres 2>$null | Out-Null
        docker exec $PgContainer psql -U superset -c "DROP DATABASE IF EXISTS superset;" postgres
        docker exec $PgContainer psql -U superset -c "CREATE DATABASE superset;" postgres
        Get-Content $DbFile -AsByteStream | & docker exec -i $PgContainer psql -U superset superset | Out-Null
        Write-Host "      Done." -ForegroundColor Green
    }

    # Restore Superset data volume
    $VolFile = Join-Path $ExtractedDir "superset_data.tar.gz"
    if (Test-Path $VolFile) {
        Write-Host "[2/3] Restoring Superset data volume..." -ForegroundColor Cyan
        $Volume = docker inspect $SupersetContainer --format '{{range .Mounts}}{{if eq .Destination "/var/lib/superset"}}{{.Name}}{{end}}{{end}}'
        if ($Volume) {
            $ExtractedDirUnix = $ExtractedDir -replace '\\', '/' -replace '^([A-Za-z]):', '/$1'
            docker run --rm -v "${Volume}:/data" -v "${ExtractedDirUnix}:/backups:ro" alpine sh -c "rm -rf /data/* && tar xzf /backups/superset_data.tar.gz -C /data"
            Write-Host "      Done." -ForegroundColor Green
        }
    }

    Write-Host "[3/3] Running database migrations..." -ForegroundColor Cyan
    docker exec $SupersetContainer superset db upgrade
    Write-Host "      Done." -ForegroundColor Green

    Remove-Item $WorkDir -Recurse -Force
    Write-Host ""
    Write-Host "Restore complete. Restart the stack:" -ForegroundColor Green
    Write-Host "  .\setup-local.ps1 -Down"
    Write-Host "  .\setup-local.ps1"
    exit 0
}

# ── BACKUP mode ───────────────────────────────────────────────────────────────

New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
$TmpDir  = Join-Path $BackupDir "tmp_$Timestamp"
$Archive = Join-Path $BackupDir "backup_${Timestamp}.tar.gz"
New-Item -ItemType Directory -Path $TmpDir | Out-Null

Write-Host ""
Write-Host "========================================"  -ForegroundColor Cyan
Write-Host " EAOHP Backup — $(Get-Date)"              -ForegroundColor Cyan
Write-Host "========================================"  -ForegroundColor Cyan

# 1. PostgreSQL
Write-Host ""
Write-Host "[1/3] Backing up PostgreSQL..." -ForegroundColor Cyan
$DbOut = Join-Path $TmpDir "database.sql.gz"
docker exec $PgContainer pg_dump -U superset superset | gzip | Set-Content $DbOut -AsByteStream
Write-Host ("      {0}  database.sql.gz" -f (Get-Item $DbOut).Length)

# 2. Superset data volume
Write-Host ""
Write-Host "[2/3] Backing up Superset data volume..." -ForegroundColor Cyan
$Volume = docker inspect $SupersetContainer --format '{{range .Mounts}}{{if eq .Destination "/var/lib/superset"}}{{.Name}}{{end}}{{end}}'
if ($Volume) {
    $TmpDirUnix = $TmpDir -replace '\\', '/' -replace '^([A-Za-z]):', '/$1'
    docker run --rm -v "${Volume}:/data:ro" -v "${TmpDirUnix}:/backups" alpine tar czf /backups/superset_data.tar.gz -C /data .
    $VolOut = Join-Path $TmpDir "superset_data.tar.gz"
    Write-Host ("      {0}  superset_data.tar.gz" -f (Get-Item $VolOut).Length)
} else {
    Write-Host "      WARNING: Superset volume not found, skipping." -ForegroundColor Yellow
}

# 3. Config files
Write-Host ""
Write-Host "[3/3] Backing up config files..." -ForegroundColor Cyan
@("superset\.env", "database\.env", "traefik\.env", "local.env") | ForEach-Object {
    if (Test-Path $_) {
        $dest = Join-Path $TmpDir ($_ -replace '\\', '_' -replace '/', '_')
        Copy-Item $_ $dest
        Write-Host "      $_"
    }
}
Copy-Item "superset\superset_config.py" $TmpDir
if (Test-Path "branding") { Copy-Item "branding" $TmpDir -Recurse }

# Bundle
Write-Host ""
Write-Host "Bundling archive..."
tar czf $Archive -C $BackupDir "tmp_$Timestamp"
Remove-Item $TmpDir -Recurse -Force

$Size = [math]::Round((Get-Item $Archive).Length / 1MB, 2)
Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host " Done: $Archive"                          -ForegroundColor Green
Write-Host " Size: ${Size} MB"                        -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
