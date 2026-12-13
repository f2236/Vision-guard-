param([string]$RuntimeRoot = (Join-Path $PSScriptRoot '..\..\runtime'))
$ErrorActionPreference = 'Stop'
$RuntimeRoot = [IO.Path]::GetFullPath($RuntimeRoot)
$statePath = Join-Path $RuntimeRoot 'demo-processes.json'
if (-not (Test-Path -LiteralPath $statePath)) { Write-Output 'No recorded demo processes.'; return }
$items = (Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json).processes
if (-not $items) { throw "Invalid demo process record: $statePath" }
[array]::Reverse($items)
foreach ($item in $items) {
    $process = Get-Process -Id $item.id -ErrorAction SilentlyContinue
    if ($process -and [math]::Abs(($process.StartTime.ToUniversalTime() - ([datetimeoffset]$item.started).UtcDateTime).TotalSeconds) -lt 2 -and $process.ProcessName -in @('python','cloudflared')) {
        # Only stop the process tree this demo recorded, including the venv launcher child.
        & taskkill.exe /PID $process.Id /T /F
        if ($LASTEXITCODE -ne 0) { throw "Could not stop demo process $($process.Id)." }
    }
}
Remove-Item -LiteralPath $statePath
Write-Output 'Demo server and tunnel stopped. The local database remains available.'
