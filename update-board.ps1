# Fills Duration, Repo and Niche on the board for videos that are already in Drive.
# .\update-board.ps1 -Video <mp4 or folder of mp4s> [-Niche <niche>] [-Repo <repo>]
param([Parameter(Mandatory)][string[]]$Video, [string]$Niche, [string]$Repo, [string]$Name, [string]$Conf = "$env:APPDATA\rclone\team-storage.conf")
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"
if (-not $Name) { throw 'Team member name is missing. Run setup.ps1 first.' }
if (-not (Get-Command ffprobe -ErrorAction SilentlyContinue)) { throw 'ffprobe is missing. Install ffmpeg first.' }
$files = @(foreach ($v in $Video) {
  if (Test-Path -LiteralPath $v -PathType Container) { Get-ChildItem -LiteralPath $v -Recurse -Filter *.mp4 } else { Get-Item -LiteralPath $v }
})
$ErrorActionPreference = 'Continue'
$drive = @(& $rclone @rc md5sum central:videos --include '/*/FINAL.mp4')
if ($LASTEXITCODE) { throw 'rclone failed: md5sum' }
$ErrorActionPreference = 'Stop'
foreach ($f in $files) {
  $hash = (Get-FileHash -LiteralPath $f.FullName -Algorithm MD5).Hash.ToLower()
  $match = @($drive | Where-Object { $_ -like "$hash *" })
  if (-not $match) { Write-Host "SKIPPED, not in Drive: $($f.Name)"; continue }
  $r = $Repo
  if (-not $r -and (Get-Command git -ErrorAction SilentlyContinue)) {
    $ErrorActionPreference = 'Continue'
    $url = & git -C $f.DirectoryName remote get-url origin 2>$null
    $ErrorActionPreference = 'Stop'
    if ($url) { $r = ($url -replace '\.git$' -replace '^.*[/:]') }
  }
  $n = $Niche
  if (-not $n) { $n = @{ 'court-studio' = 'Court'; 'interrogation-studio' = 'Interrogation' }["$r"] }
  $duration = 0
  try { $duration = [long]([double]::Parse("$(& ffprobe -v error -show_entries format=duration -of csv=p=0 $f.FullName)", [Globalization.CultureInfo]::InvariantCulture) * 1000) } catch {}
  foreach ($line in $match) {
    $folder = $line.Substring(34) -replace '/FINAL\.mp4$'
    Send-Board @{ action = 'meta'; video = $folder; niche = "$n"; repo = "$r"; duration = $duration } | Out-Null
    Write-Host "Updated: $folder"
  }
}
