param(
    [string]$RuntimeRoot = (Join-Path $PSScriptRoot '..\..\runtime'),
    [int]$Port = 8765
)
$ErrorActionPreference = 'Stop'
$RuntimeRoot = [IO.Path]::GetFullPath($RuntimeRoot)
$statePath = Join-Path $RuntimeRoot 'demo-processes.json'
$items = (Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json).processes
if (-not $items) { throw 'Demo process record is missing. Start the demo first.' }
$localUrl = "http://127.0.0.1:$Port"
$health = Invoke-RestMethod -Uri "$localUrl/api/health" -TimeoutSec 5
if ($health.status -ne 'healthy') { throw 'Local backend is not healthy; public tunnel was not changed.' }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$logPath = Join-Path $RuntimeRoot "tunnel-reconnect-$stamp.log"
$exe = Join-Path $RuntimeRoot 'tools\cloudflared.exe'
$candidate = Start-Process -FilePath $exe -ArgumentList @('--no-autoupdate','tunnel','--url',$localUrl,'--protocol','http2','--edge-ip-version','4','--logfile',$logPath) -WorkingDirectory $RuntimeRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $RuntimeRoot "tunnel-reconnect-$stamp-stdout.log") -RedirectStandardError (Join-Path $RuntimeRoot "tunnel-reconnect-$stamp-stderr.log")
$verified = $false
$consecutive = 0
try {
    for ($attempt=0; $attempt -lt 45; $attempt++) {
        if ($candidate.HasExited) { throw "New tunnel exited. See $logPath" }
        if (Test-Path -LiteralPath $logPath) {
            $match = [regex]::Match((Get-Content -LiteralPath $logPath -Raw), 'https://[a-z0-9-]+\.trycloudflare\.com')
            if ($match.Success) {
                try {
                    $health = Invoke-RestMethod -Uri "$($match.Value)/api/health" -Headers @{'Cache-Control'='no-cache'} -TimeoutSec 6
                    if ($health.status -eq 'healthy') { $consecutive++ } else { $consecutive = 0 }
                    if ($consecutive -ge 2) { $verified = $true; break }
                } catch { $consecutive = 0 }
            }
        }
        Start-Sleep -Seconds 1
    }
    if (-not $verified) { throw "New tunnel did not pass public health checks; existing tunnel preserved. See $logPath" }
    $oldTunnels = @($items | Where-Object { $_.kind -eq 'tunnel' })
    $newItems = @($items | Where-Object { $_.kind -ne 'tunnel' })
    $newItems += @{id=$candidate.Id;started=$candidate.StartTime.ToUniversalTime().ToString('o');kind='tunnel';log=$logPath}
    @{processes=$newItems} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $statePath -Encoding UTF8
    $match.Value | Set-Content -LiteralPath (Join-Path $RuntimeRoot 'demo-url.txt')
    foreach ($old in $oldTunnels) {
        $process = Get-Process -Id $old.id -ErrorAction SilentlyContinue
        if ($process -and $process.ProcessName -eq 'cloudflared' -and [math]::Abs(($process.StartTime.ToUniversalTime()-([datetimeoffset]$old.started).UtcDateTime).TotalSeconds) -lt 2) {
            Stop-Process -Id $process.Id -Force
        }
    }
    Write-Output "Verified public demo: $($match.Value)"
    Write-Output 'The application and database were left running. Use this new link.'
} catch {
    if (-not $verified -and -not $candidate.HasExited) { $candidate.Kill() }
    throw
}
