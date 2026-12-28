# One-time setup of the team storage on this PC. The key is asked only once.
param([string]$OutFile = "$env:APPDATA\rclone\team-storage.conf", [string]$KeyFile, [string]$Name)
$ErrorActionPreference = 'Stop'
$gate = 'https://team-storage-gate.team-storage-cloudflare.workers.dev/token'
# Tells the owner that this member's setup worked.
function Send-Hello($k) {
  try {
    $body = @{ key = $k; name = $Name; action = 'list' } | ConvertTo-Json
    Invoke-RestMethod -Method Post -Uri ($gate -replace '/token$', '/board') -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) | Out-Null
  } catch {}
}
function Find-Rclone {
  $c = Get-Command rclone -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Rclone.Rclone*" -Recurse -Filter rclone.exe -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
}
$rclone = Find-Rclone
if (-not $rclone) { winget install --id Rclone.Rclone -e --accept-source-agreements --accept-package-agreements; $rclone = Find-Rclone }
if (-not $rclone) { throw 'rclone is not installed' }
if (-not (Get-Command ffprobe -ErrorAction SilentlyContinue)) {
  try { winget install --id Gyan.FFmpeg -e --accept-source-agreements --accept-package-agreements | Out-Null } catch {}
  if (-not (Get-Command ffprobe -ErrorAction SilentlyContinue)) {
    Write-Warning 'ffprobe (ffmpeg) not found in PATH. Restart terminal after install, or install ffmpeg so uploads log video duration.'
  }
}
# The team member name is required: the board shows who did what.
New-Item -ItemType Directory -Force (Split-Path $OutFile) | Out-Null
$nameFile = Join-Path (Split-Path $OutFile) 'team-member.txt'
if (-not $Name -and (Test-Path $nameFile)) { $Name = Get-Content $nameFile -Raw -Encoding UTF8 }
$Name = "$Name".Trim()
while ($Name -notmatch '^[\p{L}\p{M}\p{N} _.-]{2,40}$') { $Name = "$(Read-Host 'Your name (team member, required)')".Trim() }
[IO.File]::WriteAllText($nameFile, $Name)
if (Test-Path $OutFile) {
  & $rclone --config $OutFile lsf central: | Out-Null
  if (-not $LASTEXITCODE) {
    Send-Hello (Select-String -Path $OutFile -Pattern '^client_secret = (.+)$' | Select-Object -First 1).Matches[0].Groups[1].Value
    Write-Host 'Already set up on this PC. No key needed.'; return
  }
}
if ($KeyFile) { $key = (Get-Content $KeyFile -Raw).Trim() }
else {
  $s = Read-Host 'Key from the owner' -AsSecureString
  $key = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)).Trim()
}
$conf = @()
foreach ($n in 1..3) {
  $conf += "[gdrive$n]", 'type = drive', 'scope = drive', 'client_id = team', "client_secret = $key", "token_url = $gate",
    "token = {`"access_token`":`"x`",`"token_type`":`"Bearer`",`"refresh_token`":`"gdrive$n`",`"expiry`":`"2000-01-01T00:00:00Z`"}", ''
}
$conf += '[central]', 'type = union', 'upstreams = gdrive1:EMERGE-CENTRAL gdrive2:EMERGE-CENTRAL gdrive3:EMERGE-CENTRAL', 'create_policy = mfs', 'search_policy = ff'
[IO.File]::WriteAllLines($OutFile, [string[]]$conf)
$ErrorActionPreference = 'Continue'
& $rclone --config $OutFile lsf central:
if ($LASTEXITCODE) { Remove-Item $OutFile; Write-Host 'Setup failed: wrong or removed key, or no internet.'; exit 1 }
Send-Hello $key
Write-Host 'Ready. You will not be asked for the key again on this PC.'