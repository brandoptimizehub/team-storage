# Shared video board for all PCs: .\board.ps1 list | take <video> | done <video> [-Link <url>] [-Channel <name>] | release <video>
# For an old upload that is not in storage: done <video> [-Link <url>] -File <local mp4>
param([Parameter(Mandatory)][ValidateSet('list','take','done','release')][string]$Action, [string]$Video, [string]$Link, [string]$Channel, [string]$File,
  [string]$Conf = "$env:APPDATA\rclone\team-storage.conf")
$ErrorActionPreference = 'Stop'
$line = Select-String -Path $Conf -Pattern '^client_secret = (.+)$' | Select-Object -First 1
if (-not $line) { throw 'Run setup.ps1 first' }
$hash = $null
if ($File) { $hash = (Get-FileHash -LiteralPath $File -Algorithm MD5).Hash.ToLower() }
elseif ($Action -in 'take','done') {
  $rclone = (Get-Command rclone -ErrorAction SilentlyContinue).Source
  if (-not $rclone) { $rclone = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Rclone.Rclone*" -Recurse -Filter rclone.exe | Select-Object -First 1 -ExpandProperty FullName }
  $ErrorActionPreference = 'Continue'
  $sum = & $rclone --config $Conf md5sum "central:videos/$Video" --include '/FINAL.mp4' 2>$null
  $ErrorActionPreference = 'Stop'
  if ("$sum" -match '^([0-9a-f]{32})\s') { $hash = $Matches[1] }
  elseif ($Action -eq 'take') { Write-Host "REFUSED: no FINAL.mp4 found in central:videos/$Video"; exit 1 }
}
$body = @{ key = $line.Matches[0].Groups[1].Value; action = $Action; video = $Video; link = $Link; channel = $Channel; hash = $hash } | ConvertTo-Json
try {
  Invoke-RestMethod -Method Post -Uri 'https://team-storage-gate.team-storage-cloudflare.workers.dev/board' -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) | ConvertTo-Json -Depth 5
} catch {
  if ($_.ErrorDetails.Message) { Write-Host "REFUSED: $($_.ErrorDetails.Message)" } else { Write-Host "REFUSED: $($_.Exception.Message)" }
  exit 1
}
