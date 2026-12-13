param(
    [string]$RuntimeRoot = (Join-Path $PSScriptRoot '..\..\runtime'),
    [int]$Port = 8000,
    [switch]$StartLocalDatabase
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
$RuntimeRoot = [IO.Path]::GetFullPath($RuntimeRoot)
$pythonExe = Join-Path $RuntimeRoot 'venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $pythonExe)) { throw "Python runtime missing: $pythonExe" }
if (-not (Test-Path -LiteralPath (Join-Path $projectRoot 'backend\.env'))) {
    throw 'Create backend/.env from its template before starting.'
}
$env:TEMP = Join-Path $RuntimeRoot 'temp'
$env:TMP = $env:TEMP
$env:YOLO_CONFIG_DIR = Join-Path $RuntimeRoot 'ultralytics'
$env:PYTHONDONTWRITEBYTECODE = '1'
if ($StartLocalDatabase) {
    $pgCtl = 'C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe'
    $dataRoot = Join-Path $RuntimeRoot 'postgres-data'
    if (-not (Test-Path -LiteralPath (Join-Path $dataRoot 'PG_VERSION'))) { throw 'Local test database has not been initialized.' }
    if (-not (Test-Path -LiteralPath $pgCtl)) { throw 'PostgreSQL 18 pg_ctl.exe was not found; start the configured database manually.' }
    & $pgCtl -D $dataRoot status *> $null
    if ($LASTEXITCODE -ne 0) {
        & $pgCtl -D $dataRoot -l (Join-Path $RuntimeRoot 'postgres.log') -o '-h 127.0.0.1 -p 55432' -w start
        if ($LASTEXITCODE -ne 0) { throw 'Local database startup failed.' }
    }
}
Push-Location (Join-Path $projectRoot 'backend')
try {
    # One process preserves shared camera captures and a single compliance scheduler.
    & $pythonExe -B -m uvicorn main:app --host 127.0.0.1 --port $Port --workers 1 --timeout-graceful-shutdown 10
    if ($LASTEXITCODE -ne 0) { throw "Backend exited with code $LASTEXITCODE" }
} finally { Pop-Location }
