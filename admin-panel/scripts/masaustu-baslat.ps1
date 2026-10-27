$ErrorActionPreference = "Stop"
$panel = Split-Path -Parent $PSScriptRoot
Set-Location $panel

if (-not (Test-Path (Join-Path $panel ".env.local")) -or -not (Test-Path (Join-Path $panel "service-account.json"))) {
  Add-Type -AssemblyName System.Windows.Forms
  [System.Windows.Forms.MessageBox]::Show(
    "Admin paneli acilamadi.`n`nadmin-panel klasorunde .env.local ve service-account.json yok.`nFirebase web ayari ve servis hesabi konmadan panel veri gosteremez.",
    "Sunshine Admin"
  ) | Out-Null
  exit 1
}

if (-not (Test-Path (Join-Path $panel "node_modules"))) {
  npm install
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

$busy = Get-NetTCPConnection -LocalPort 3000 -State Listen -ErrorAction SilentlyContinue
if (-not $busy) {
  Start-Process -FilePath "npm.cmd" -ArgumentList "run","dev" -WorkingDirectory $panel -WindowStyle Minimized
  $deadline = (Get-Date).AddSeconds(45)
  do {
    Start-Sleep -Milliseconds 500
    try {
      $ping = Invoke-WebRequest -Uri "http://127.0.0.1:3000" -UseBasicParsing -TimeoutSec 2
      if ($ping.StatusCode -ge 200) { break }
    } catch {}
  } while ((Get-Date) -lt $deadline)
}

Start-Process "http://localhost:3000"
