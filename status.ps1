# Writes VIDEO-STATUS.md in this folder: which videos are in Drive and which are on YouTube.
# .\status.ps1 -Folder <where your finished videos are>   (the folder is remembered)
# Videos are matched by file fingerprint, so names do not have to be the same.
param([string]$Folder, [string]$Conf = "$env:APPDATA\rclone\team-storage.conf")
$ErrorActionPreference = 'Stop'
$cacheFile = Join-Path $PSScriptRoot '.status-cache.json'
$cache = @{ folder = ''; files = @{} }
if (Test-Path $cacheFile) {
  $old = Get-Content $cacheFile -Raw -Encoding UTF8 | ConvertFrom-Json
  $cache.folder = $old.folder
  $old.files.psobject.Properties | ForEach-Object { $cache.files[$_.Name] = $_.Value }
}
if ($Folder) { $cache.folder = (Resolve-Path -LiteralPath $Folder).Path }

$rclone = (Get-Command rclone -ErrorAction SilentlyContinue).Source
if (-not $rclone) { $rclone = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Rclone.Rclone*" -Recurse -Filter rclone.exe | Select-Object -First 1 -ExpandProperty FullName }
if (Test-Path $Conf) {
  $rc = @('--config', $Conf)
  $key = (Select-String -Path $Conf -Pattern '^client_secret = (.+)$' | Select-Object -First 1).Matches[0].Groups[1].Value
} else {
  # Owner PC: default rclone config and the owner key.
  $rc = @()
  $key = (Get-Content "$env:APPDATA\rclone\team-keys.json" -Raw | ConvertFrom-Json).owner
}
if (-not $key) { throw 'Run setup.ps1 first' }

$board = Invoke-RestMethod -Method Post -Uri 'https://team-storage-gate.team-storage-cloudflare.workers.dev/board' -ContentType 'application/json' -Body (@{ key = $key; action = 'list' } | ConvertTo-Json)
$entries = @($board.psobject.Properties | ForEach-Object { [pscustomobject]@{ name = $_.Name.Substring(2); e = $_.Value } })

$ErrorActionPreference = 'Continue'
$sums = & $rclone @rc md5sum central:videos --include '/*/FINAL.mp4'
$code = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
if ($code) { throw 'Could not read Drive, status not updated' }
$drive = @{}
foreach ($s in $sums) { if ($s -match '^([0-9a-f]{32})\s+(.+)/FINAL\.mp4$' -and $Matches[2] -ne '_TEMPLATE') { $drive[$Matches[2]] = $Matches[1] } }

# Finished videos on this PC, one row per project folder.
$local = [ordered]@{}
if ($cache.folder) {
  foreach ($f in Get-ChildItem -LiteralPath $cache.folder -Recurse -File -Filter 'final*.mp4' -ErrorAction SilentlyContinue | Sort-Object FullName) {
    $stamp = "$($f.Length)|$($f.LastWriteTimeUtc.Ticks)"
    $hit = $cache.files[$f.FullName]
    if (-not $hit -or $hit.stamp -ne $stamp) {
      $hit = [pscustomobject]@{ stamp = $stamp; md5 = (Get-FileHash -LiteralPath $f.FullName -Algorithm MD5).Hash.ToLower() }
      $cache.files[$f.FullName] = $hit
    }
    $dir = $f.Directory
    if ($dir.Name -eq 'out') { $dir = $dir.Parent }
    if (-not $local.Contains($dir.Name)) { $local[$dir.Name] = @() }
    $local[$dir.Name] += $hit.md5
  }
}
$cache | ConvertTo-Json -Depth 4 | Set-Content $cacheFile -Encoding UTF8

$words = @{ TAKEN = 'taken, not uploaded yet'; COMPLETE = 'complete (upload now or later)'; UPLOADED = 'uploaded' }
function Get-Row($name, $hashes, $onPc) {
  $inDrive = @($drive.Keys | Where-Object { $_ -eq $name -or $hashes -contains $drive[$_] }) | Select-Object -First 1
  $all = @($hashes) + @(if ($inDrive) { $drive[$inDrive] })
  $b = $entries | Where-Object { $_.name -eq $name -or $_.name -eq $inDrive -or $all -contains $_.e.hash } | Select-Object -First 1
  $yt = if ($b) { $words[$b.e.status] } else { 'no record' }
  "| $name | $(if ($onPc) {'yes'} else {'no'}) | $(if ($inDrive) {'yes'} else {'NO'}) | $yt | $(if ($b.e.name) {$b.e.name} else {$b.e.by}) | $($b.e.link) |"
}
$rows = @(foreach ($n in $local.Keys) { Get-Row $n $local[$n] $true })
$localHashes = @($local.Values | ForEach-Object { $_ })
foreach ($n in $drive.Keys | Sort-Object) {
  if (-not $local.Contains($n) -and $localHashes -notcontains $drive[$n]) { $rows += Get-Row $n @($drive[$n]) $false }
}
$inDriveCount = @($rows | Where-Object { ($_ -split '\|')[3].Trim() -eq 'yes' }).Count
$noRecord = @($rows | Where-Object { $_ -like '*| no record |*' }).Count
$head = @(
  '# Video status',
  "Updated $((Get-Date).ToString('yyyy-MM-dd HH:mm')) by status.ps1. Do not edit by hand.",
  "Total $($rows.Count), in Drive $inDriveCount, no YouTube record $noRecord.",
  '"no record" means nobody wrote it on the board. It may still be on YouTube.',
  '',
  '| Video | On this PC | Drive | YouTube | By | Link |',
  '|---|---|---|---|---|---|')
$out = Join-Path $PSScriptRoot 'VIDEO-STATUS.md'
($head + $rows) | Set-Content $out -Encoding UTF8
$head[2]
"Written: $out"
