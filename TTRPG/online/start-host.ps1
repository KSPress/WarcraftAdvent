param(
    [int]$Port = 8790,
    [string]$WebRoot = "",
    [string]$Database = "",
    [switch]$Cloudflare
)

$ErrorActionPreference = 'Stop'
$workspace = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
if (!$WebRoot) { $WebRoot = Join-Path $workspace 'TTRPG/builds/online-web' }
if (!$Database) { $Database = Join-Path $workspace 'TTRPG/builds/online-data/chronicles.sqlite' }
foreach ($file in @('index.html', 'index.wasm', 'index.pck')) {
    if (!(Test-Path -LiteralPath (Join-Path $WebRoot $file) -PathType Leaf)) {
        throw "The hosted browser export is missing $file."
    }
}

$logs = (New-Item -ItemType Directory -Force (Join-Path $workspace 'TTRPG/builds/online-logs')).FullName
$node = (Get-Command node -CommandType Application | Select-Object -First 1).Source
$env:WA_WEB_ROOT = (Resolve-Path -LiteralPath $WebRoot).Path
$env:WA_DATABASE = $Database
$env:WA_ONLINE_PORT = [string]$Port
$env:WA_TRUST_TUNNEL = if ($Cloudflare) { '1' } else { '0' }
$entry = 'TTRPG/online/server.mjs'
$process = Start-Process -FilePath $node -ArgumentList $entry -WorkingDirectory $workspace -WindowStyle Hidden -PassThru `
    -RedirectStandardOutput (Join-Path $logs 'host.log') -RedirectStandardError (Join-Path $logs 'host-errors.log')
$local = "http://127.0.0.1:$Port"
$deadline = (Get-Date).AddSeconds(15)
do {
    $process.Refresh()
    if ($process.HasExited) { throw "The host stopped. See $logs/host-errors.log." }
    try {
        $health = Invoke-RestMethod -Uri "$local/api/health" -TimeoutSec 2
    } catch {
        Start-Sleep -Milliseconds 300
    }
} until ($health.service -eq 'warcraft-adventures' -or (Get-Date) -ge $deadline)
if ($health.service -ne 'warcraft-adventures') { throw 'The desktop host did not respond.' }
Write-Output "$local/ (server PID $($process.Id))"
