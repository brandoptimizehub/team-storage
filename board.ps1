# Shared video board for all PCs: .\board.ps1 list | take <video> | done <video> [-Link <url>] [-Channel <name>] | release <video>
# For an old upload that is not in storage: done <video> [-Link <url>] -File <local mp4>
param([Parameter(Mandatory)][ValidateSet('list','take','done','release')][string]$Action, [string]$Video, [string]$Link, [string]$Channel, [string]$File,
  [string]$Name, [string]$Conf = "$env:APPDATA\rclone\team-storage.conf")
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"
if ($Action -ne 'list' -and -not $Name) { throw 'Team member name is missing. Run setup.ps1 first.' }
if ($Action -eq 'done' -and $Link -notmatch '^https?://(www\.|m\.)?(youtube\.com/|youtu\.be/)') {
  Write-Host 'REFUSED: -Link must be a valid YouTube URL (https://youtu.be/... or https://www.youtube.com/...) when marking done.'
  exit 1
}
if ($Action -eq 'done' -and -not "$Channel".Trim()) {
  Write-Host 'REFUSED: -Channel is required when marking done.'
  exit 1
}
$hash = $null
if ($File) { $hash = (Get-FileHash -LiteralPath $File -Algorithm MD5).Hash.ToLower() }
elseif ($Action -in 'take','done') {
  $ErrorActionPreference = 'Continue'
  $sum = & $rclone @rc md5sum "central:videos/$Video" --include '/FINAL.mp4' 2>$null
  $ErrorActionPreference = 'Stop'
  if ("$sum" -match '^([0-9a-f]{32})\s') { $hash = $Matches[1] }
  elseif ($Action -eq 'take') { Write-Host "REFUSED: no FINAL.mp4 found in central:videos/$Video"; exit 1 }
}
try {
  Send-Board @{ action = $Action; video = $Video; link = $Link; channel = $Channel; hash = $hash } | ConvertTo-Json -Depth 5
} catch {
  if ($_.ErrorDetails.Message) { Write-Host "REFUSED: $($_.ErrorDetails.Message)" } else { Write-Host "REFUSED: $($_.Exception.Message)" }
  exit 1
}