# Shared video board for all PCs: .\board.ps1 list | take <video> | done <video> -Link <url> -Channel <name> | release <video>
param([Parameter(Mandatory)][ValidateSet('list','take','done','release')][string]$Action, [string]$Video, [string]$Link, [string]$Channel,
  [string]$Conf = "$env:APPDATA\rclone\team-storage.conf")
$ErrorActionPreference = 'Stop'
$line = Select-String -Path $Conf -Pattern '^client_secret = (.+)$' | Select-Object -First 1
if (-not $line) { throw 'Run setup.ps1 first' }
$body = @{ key = $line.Matches[0].Groups[1].Value; action = $Action; video = $Video; link = $Link; channel = $Channel } | ConvertTo-Json
try {
  Invoke-RestMethod -Method Post -Uri 'https://team-storage-gate.team-storage-cloudflare.workers.dev/board' -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) | ConvertTo-Json -Depth 5
} catch {
  if ($_.ErrorDetails.Message) { Write-Host "REFUSED: $($_.ErrorDetails.Message)" } else { Write-Host "REFUSED: $($_.Exception.Message)" }
  exit 1
}
