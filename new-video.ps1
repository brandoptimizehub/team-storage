# Puts a finished video into its own folder. A random code keeps folder names unique.
# .\new-video.ps1 -Video <mp4> -Channel <name> -Title <short title> [-Thumbnail <jpg>] [-Info <upload.md>] [-Captions <srt>] [-Niche <niche>] [-Repo <repo>]
# Niche and repo are logged on the board. Duration is sent with the upload (needs ffprobe); Drive fills it otherwise.
param([Parameter(Mandatory)][string]$Video, [Parameter(Mandatory)][string]$Channel, [Parameter(Mandatory)][string]$Title,
  [string]$Thumbnail, [string]$Info, [string]$Captions, [string]$Name, [string]$Niche, [string]$Repo, [string]$Conf = "$env:APPDATA\rclone\team-storage.conf")
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"
if (-not $Name) { throw 'Team member name is missing. Run setup.ps1 first.' }
foreach ($f in $Video, $Thumbnail, $Info, $Captions) { if ($f -and -not (Test-Path -LiteralPath $f)) { throw "File not found: $f" } }
if (-not $Repo) {
  # The repo that made the video, when the mp4 is still inside it.
  $git = Get-Command git -ErrorAction SilentlyContinue
  if ($git) {
    $ErrorActionPreference = 'Continue'
    $url = & $git -C (Split-Path (Resolve-Path -LiteralPath $Video).Path) remote get-url origin 2>$null
    $ErrorActionPreference = 'Stop'
    if ($url) { $Repo = ($url -replace '\.git$' -replace '^.*[/:]') }
  }
}
if (-not $Niche) { $Niche = @{ 'court-studio' = 'Court'; 'interrogation-studio' = 'Interrogation' }["$Repo"] }
if (-not $Repo -or -not $Niche) { throw 'Pass -Repo <repo that made the video> and -Niche <niche>. The board logs both.' }
function Invoke-Rclone {
  $ErrorActionPreference = 'Continue'
  & $rclone @rc --retries 5 --low-level-retries 10 --retries-sleep 5s @args
  if ($LASTEXITCODE) { throw "rclone failed: $($args[0])" }
}
$hash = (Get-FileHash -LiteralPath $Video -Algorithm MD5).Hash.ToLower()
$same = @(Invoke-Rclone md5sum central:videos --include '/*/FINAL.mp4') | Where-Object { $_ -like "$hash *" } | Select-Object -First 1
if ($same) { Write-Host "REFUSED: this video is already in Drive: $($same.Substring(34) -replace '/FINAL\.mp4$')"; exit 1 }
function Get-Slug($t) { $x = ($t.ToLower() -replace '[^a-z0-9]+', '-').Trim('-'); if ($x.Length -gt 40) { $x = $x.Substring(0, 40).Trim('-') }; if ($x) { $x } else { 'video' } }
$code = -join ([guid]::NewGuid().ToString('N')[0..5])
$folder = "$(Get-Date -Format yyyy-MM-dd)_$(($Channel -replace '[^A-Za-z0-9-]+', '-').Trim('-'))_$(Get-Slug $Title)_$code"
$dest = "central:videos/$folder"
$tmp = Join-Path ([IO.Path]::GetTempPath()) "upload-$code.md"
if ($Info) { $text = Get-Content -LiteralPath $Info -Raw -Encoding UTF8 }
else { $text = @(Invoke-Rclone cat central:videos/_TEMPLATE/upload.md) -join "`n" }
[IO.File]::WriteAllText($tmp, "$($text.TrimEnd())`nadded_by: $Name`n")
try {
  Invoke-Rclone copyto $Video "$dest/FINAL.mp4" -P
  $remoteSum = @(Invoke-Rclone md5sum "$dest/FINAL.mp4") -join ''
  if ($remoteSum -notmatch "^$hash\s") { throw "Drive MD5 mismatch after upload for $dest/FINAL.mp4" }
  Invoke-Rclone copyto $tmp "$dest/upload.md"
  if ($Thumbnail) { Invoke-Rclone copyto $Thumbnail "$dest/thumbnail.jpg" }
  if ($Captions) { Invoke-Rclone copyto $Captions "$dest/captions.srt" }
} finally { Remove-Item $tmp }
$duration = 0
if (Get-Command ffprobe -ErrorAction SilentlyContinue) {
  try { $duration = [long]([double]::Parse("$(& ffprobe -v error -show_entries format=duration -of csv=p=0 $Video)", [Globalization.CultureInfo]::InvariantCulture) * 1000) } catch {}
}
if ($duration -eq 0) { Write-Warning 'ffprobe missing or failed: duration sent as 0. Run setup.ps1 or install ffmpeg.' }
Send-Board @{ action = 'add'; video = $folder; niche = $Niche; repo = $Repo; duration = $duration } | Out-Null
Write-Host "Folder: $folder"