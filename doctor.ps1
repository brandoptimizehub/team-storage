# Read-only health check for team storage setup on this PC.
# .\doctor.ps1
param([string]$Conf = "$env:APPDATA\rclone\team-storage.conf")
$ErrorActionPreference = 'Continue'
$fail = 0
function Check($label, $ok, $detail) {
  $tag = if ($ok) { 'PASS' } else { $script:fail++; 'FAIL' }
  Write-Host ("[{0}] {1,-16} {2}" -f $tag, $label, $detail)
}

$rclone = (Get-Command rclone -ErrorAction SilentlyContinue).Source
if (-not $rclone) { $rclone = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Rclone.Rclone*" -Recurse -Filter rclone.exe -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName }
Check 'rclone' ([bool]$rclone) $(if ($rclone) { $rclone } else { 'missing - run setup.ps1' })

$ffprobe = (Get-Command ffprobe -ErrorAction SilentlyContinue).Source
Check 'ffprobe' ([bool]$ffprobe) $(if ($ffprobe) { $ffprobe } else { 'missing - install ffmpeg (winget install Gyan.FFmpeg)' })

$hasConf = Test-Path $Conf
$hasOwner = Test-Path "$env:APPDATA\rclone\team-keys.json"
Check 'config/key' ($hasConf -or $hasOwner) $(if ($hasConf) { $Conf } elseif ($hasOwner) { 'owner team-keys.json' } else { 'missing - run setup.ps1' })

$nameFile = Join-Path (Split-Path $Conf) 'team-member.txt'
$memberName = if (Test-Path $nameFile) { (Get-Content $nameFile -Raw -Encoding UTF8).Trim() } else { '' }
Check 'team-member' ([bool]$memberName) $(if ($memberName) { $memberName } else { 'missing - run setup.ps1' })

if ($rclone -and ($hasConf -or $hasOwner)) {
  $rc = if ($hasConf) { @('--config', $Conf) } else { @() }
  $null = & $rclone @rc lsf central: 2>$null
  Check 'Drive (central:)' ($LASTEXITCODE -eq 0) $(if ($LASTEXITCODE -eq 0) { 'reachable' } else { 'failed - check key or internet' })
}

try {
  . "$PSScriptRoot\common.ps1"
  $board = Send-Board @{ action = 'list' }
  $count = @($board.psobject.Properties).Count
  Check 'Board API' $true "reachable ($count entries)"
} catch {
  Check 'Board API' $false $_.Exception.Message
}

if ($fail -gt 0) { Write-Host "`n$fail check(s) failed."; exit 1 }
Write-Host "`nAll checks passed."