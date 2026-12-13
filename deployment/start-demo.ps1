param(
    [switch]$Public,
    [string]$RuntimeRoot = (Join-Path $PSScriptRoot '..\..\runtime'),
    [int]$Port = 8765
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
$RuntimeRoot = [IO.Path]::GetFullPath($RuntimeRoot)
$pythonExe = Join-Path $RuntimeRoot 'venv\Scripts\python.exe'
$statePath = Join-Path $RuntimeRoot 'demo-processes.json'
if (-not (Test-Path -LiteralPath $pythonExe)) { throw 'Python runtime is missing.' }
if (-not (Test-Path -LiteralPath (Join-Path $projectRoot 'frontend\build\index.html'))) { throw 'Build the frontend with REACT_APP_API_BASE_URL=/api first.' }
if (Test-Path -LiteralPath $statePath) {
    $existing = (Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json).processes
    if (-not $existing) { throw "Invalid demo process record: $statePath" }
    foreach ($item in $existing) {
        $running = Get-Process -Id $item.id -ErrorAction SilentlyContinue
        if ($running -and [math]::Abs(($running.StartTime.ToUniversalTime() - ([datetimeoffset]$item.started).UtcDateTime).TotalSeconds) -lt 2) {
            throw "Demo is already running. Check $RuntimeRoot\demo-url.txt or run deployment\stop-demo.ps1 first."
        }
    }
}
$pgCtl = 'C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe'
$dataRoot = Join-Path $RuntimeRoot 'postgres-data'
if (-not (Test-Path -LiteralPath (Join-Path $dataRoot 'PG_VERSION'))) { throw 'Initialize the isolated local database first.' }
& $pgCtl -D $dataRoot status *> $null
if ($LASTEXITCODE -ne 0) {
    & $pgCtl -D $dataRoot -l (Join-Path $RuntimeRoot 'postgres.log') -o '-h 127.0.0.1 -p 55432' -w start
    if ($LASTEXITCODE -ne 0) { throw 'Database startup failed.' }
}
$env:TEMP = Join-Path $RuntimeRoot 'temp'
$env:TMP = $env:TEMP
$env:YOLO_CONFIG_DIR = Join-Path $RuntimeRoot 'ultralytics'
$env:PYTHONDONTWRITEBYTECODE = '1'
$server = Start-Process -FilePath $pythonExe -ArgumentList @('-B','-m','uvicorn','deployment.server:app','--host','127.0.0.1','--port',"$Port",'--workers','1','--timeout-graceful-shutdown','10') -WorkingDirectory $projectRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $RuntimeRoot 'demo-server.log') -RedirectStandardError (Join-Path $RuntimeRoot 'demo-server-error.log')
$processes = @(@{ id=$server.Id; started=$server.StartTime.ToUniversalTime().ToString('o'); kind='server' })
@{ processes = $processes } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $statePath -Encoding UTF8
$ready = $false
for ($attempt=0; $attempt -lt 45; $attempt++) {
    if ($server.HasExited) { throw "Server exited. See $RuntimeRoot\demo-server-error.log" }
    try {
        $response = Invoke-WebRequest -Uri "http://127.0.0.1:$Port/api/health" -UseBasicParsing -TimeoutSec 2
        if ($response.StatusCode -eq 200) { $ready = $true; break }
    } catch { Start-Sleep -Seconds 1 }
}
if (-not $ready) { throw "Server did not become ready. See $RuntimeRoot\demo-server-error.log" }
$localUrl = "http://127.0.0.1:$Port"
$localUrl | Set-Content -LiteralPath (Join-Path $RuntimeRoot 'demo-url.txt')
Write-Output "Local demo: $localUrl"
if ($Public) {
    $tunnelExe = Join-Path $RuntimeRoot 'tools\cloudflared.exe'
    if (-not (Test-Path -LiteralPath $tunnelExe)) { throw 'Install cloudflared in runtime\tools first. The local demo is running.' }
    $logPath = Join-Path $RuntimeRoot ('tunnel-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
    $tunnel = Start-Process -FilePath $tunnelExe -ArgumentList @('--no-autoupdate','tunnel','--url',$localUrl,'--protocol','http2','--edge-ip-version','4','--logfile',$logPath) -WorkingDirectory $RuntimeRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $RuntimeRoot 'tunnel-stdout.log') -RedirectStandardError (Join-Path $RuntimeRoot 'tunnel-stderr.log')
    $processes += @{ id=$tunnel.Id; started=$tunnel.StartTime.ToUniversalTime().ToString('o'); kind='tunnel' }
    @{ processes = $processes } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $statePath -Encoding UTF8
    for ($attempt=0; $attempt -lt 45; $attempt++) {
        if ($tunnel.HasExited) { throw "Tunnel exited. See $RuntimeRoot\tunnel-stderr.log" }
        if (Test-Path -LiteralPath $logPath) {
            $match = [regex]::Match((Get-Content -LiteralPath $logPath -Raw), 'https://[a-z0-9-]+\.trycloudflare\.com')
            if ($match.Success) {
                try {
                    $publicHealth = Invoke-RestMethod -Uri "$($match.Value)/api/health" -Headers @{'Cache-Control'='no-cache'} -TimeoutSec 6
                    if ($publicHealth.status -ne 'healthy') { continue }
                } catch { Start-Sleep -Seconds 1; continue }
                $match.Value | Set-Content -LiteralPath (Join-Path $RuntimeRoot 'demo-url.txt')
                Write-Output "Public demo: $($match.Value)"
                Write-Output 'Keep this PC awake and online. Restarting creates a different public URL.'
                return
            }
        }
        Start-Sleep -Seconds 1
    }
    throw "Tunnel URL not found yet. Check $logPath"
}
