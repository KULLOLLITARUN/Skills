<#
.SYNOPSIS
  Run a local app and share it through a free Cloudflare quick tunnel, refusing to do so if it is unsafe.

.DESCRIPTION
  The app is started with HOST=127.0.0.1, PORT=<Port> and the access token in the variable named by
  -TokenVariable. The tunnel opens only after all of these hold:
    * the health path answers 200,
    * the app listens on loopback addresses only,
    * the protected path refuses a request that has no token (401 or 403).
  Press Ctrl+C to stop both. The link changes on every run.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File share-tunnel.ps1 -Name notes -App python -AppArgs server.py `
    -WorkingDirectory C:\work\notes -Port 8177 -HealthPath /health -ProtectedPath /api/notes
#>
param(
  [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name,
  [Parameter(Mandatory)][string]$App,
  [string]$AppArgs = '',
  [string]$WorkingDirectory = (Get-Location).Path,
  [Parameter(Mandatory)][int]$Port,
  [string]$HealthPath = '/health',
  [Parameter(Mandatory)][string]$ProtectedPath,
  [string]$TokenVariable = 'APP_ACCESS_TOKEN',
  [string]$Cloudflared = '',
  [switch]$NewToken,
  [switch]$NoTunnel
)

$ErrorActionPreference = 'Stop'
$logDir = Join-Path $env:TEMP "$Name-tunnel"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null

function Get-Status([string]$url) { & curl.exe -s -o NUL -w '%{http_code}' --max-time 3 $url }

function Stop-Tree($p) {
  if ($p -and -not $p.HasExited) { & taskkill.exe /PID $p.Id /T /F 2>$null | Out-Null }
}

# ---- token: saved encrypted for this Windows account, outside the project ----
$tokenFile = Join-Path $env:LOCALAPPDATA "TunnelShare\$Name.dat"
$token = $null
if (-not $NewToken -and (Test-Path -LiteralPath $tokenFile)) {
  try {
    $secure = ConvertTo-SecureString ((Get-Content -LiteralPath $tokenFile -Raw).Trim())
    $token = (New-Object System.Net.NetworkCredential('', $secure)).Password
  } catch { $token = $null }
}
if (-not $token) {
  $bytes = New-Object byte[] 24
  (New-Object System.Security.Cryptography.RNGCryptoServiceProvider).GetBytes($bytes)
  $token = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
  New-Item -ItemType Directory -Force -Path (Split-Path $tokenFile) | Out-Null
  ConvertTo-SecureString $token -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -LiteralPath $tokenFile -Encoding ascii
}

if (-not $NoTunnel -and -not $Cloudflared) {
  $found = Get-Command cloudflared -ErrorAction SilentlyContinue
  if (-not $found) { throw "cloudflared was not found. Get it from https://github.com/cloudflare/cloudflared/releases and pass -Cloudflared <path>." }
  $Cloudflared = $found.Source
}

# Never stop someone else's program: just refuse a busy port.
if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) {
  throw "Port $Port is already in use. Stop that program or choose another -Port."
}

$server = $null
$tunnel = $null
try {
  $saved = @{}
  $settings = @{ HOST = '127.0.0.1'; PORT = "$Port" }
  $settings[$TokenVariable] = $token
  foreach ($k in $settings.Keys) { $saved[$k] = [Environment]::GetEnvironmentVariable($k, 'Process'); [Environment]::SetEnvironmentVariable($k, $settings[$k], 'Process') }
  try {
    $start = @{ FilePath = $App; WorkingDirectory = $WorkingDirectory; PassThru = $true; WindowStyle = 'Hidden'
                RedirectStandardOutput = (Join-Path $logDir 'server.out.log'); RedirectStandardError = (Join-Path $logDir 'server.err.log') }
    if ($AppArgs) { $start.ArgumentList = $AppArgs }
    $server = Start-Process @start
  } finally {
    foreach ($k in $saved.Keys) { [Environment]::SetEnvironmentVariable($k, $saved[$k], 'Process') }
  }

  $local = "http://127.0.0.1:$Port"
  $code = '000'
  for ($i = 0; $i -lt 60 -and $code -ne '200' -and -not $server.HasExited; $i++) {
    Start-Sleep -Milliseconds 500
    $code = Get-Status "$local$HealthPath"
  }
  if ($code -ne '200') { throw "The app did not answer 200 on $HealthPath (got $code). See $logDir." }

  # ---- safety gates: nothing is published unless both pass ----
  $open = @(Get-NetTCPConnection -LocalPort $Port -State Listen | Where-Object { $_.LocalAddress -notmatch '^(127\.|::1$)' })
  if ($open) { throw "REFUSED: the app listens on $($open[0].LocalAddress), not only on this PC. Make it bind to 127.0.0.1." }
  $code = Get-Status "$local$ProtectedPath"
  if ($code -ne '401' -and $code -ne '403') {
    throw "REFUSED: $ProtectedPath answered $code without a token. Add access control before sharing."
  }

  $url = $local
  if (-not $NoTunnel) {
    $tlog = Join-Path $logDir 'tunnel.err.log'
    $tunnel = Start-Process -FilePath $Cloudflared -ArgumentList 'tunnel', '--no-autoupdate', '--url', $local -PassThru -WindowStyle Hidden `
      -RedirectStandardError $tlog -RedirectStandardOutput (Join-Path $logDir 'tunnel.out.log')
    $url = $null
    for ($i = 0; $i -lt 80 -and -not $url -and -not $tunnel.HasExited; $i++) {
      Start-Sleep -Milliseconds 500
      $m = Select-String -Path $tlog -Pattern 'https://[a-z0-9-]+\.trycloudflare\.com' -ErrorAction SilentlyContinue | Select-Object -First 1
      if ($m) { $url = $m.Matches[0].Value }
    }
    if (-not $url) { throw "The tunnel did not report an address. See $tlog." }
  }

  Write-Host "$Name is running."
  Write-Host "  Address : $url"
  Write-Host "  Token   : $token"
  Write-Host "Send the link and the token separately. Stop with Ctrl+C: closing the window may leave the app and the tunnel running."
  while (-not $server.HasExited) { Start-Sleep -Seconds 2 }
}
finally {
  Stop-Tree $tunnel
  Stop-Tree $server
}
