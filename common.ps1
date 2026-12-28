# Shared by board.ps1 and new-video.ps1: rclone, key and team member name.
$rclone = (Get-Command rclone -ErrorAction SilentlyContinue).Source
if (-not $rclone) { $rclone = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Rclone.Rclone*" -Recurse -Filter rclone.exe | Select-Object -First 1 -ExpandProperty FullName }
if (Test-Path $Conf) {
  $rc = @('--config', $Conf)
  $key = (Select-String -Path $Conf -Pattern '^client_secret = (.+)$' | Select-Object -First 1).Matches[0].Groups[1].Value
} else {
  # Owner PC: default rclone config and the owner key.
  $rc = @()
  $keys = "$env:APPDATA\rclone\team-keys.json"
  if (Test-Path $keys) { $key = (Get-Content $keys -Raw | ConvertFrom-Json).owner }
}
if (-not $key) { throw 'Run setup.ps1 first' }
$nameFile = Join-Path (Split-Path $Conf) 'team-member.txt'
if (-not $Name -and (Test-Path $nameFile)) { $Name = (Get-Content $nameFile -Raw -Encoding UTF8).Trim() }
$api = 'https://team-storage-gate.team-storage-cloudflare.workers.dev/board'
function Send-Board($body) {
  $body.key = $key; $body.name = $Name
  $payload = [Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json))
  for ($attempt = 1; $attempt -le 3; $attempt++) {
    try {
      return Invoke-RestMethod -Method Post -Uri $api -ContentType 'application/json; charset=utf-8' -Body $payload
    } catch {
      $code = 0
      try { $code = [int]$_.Exception.Response.StatusCode } catch {}
      if (($code -ge 400 -and $code -lt 500) -or $attempt -eq 3) { throw }
      Start-Sleep -Seconds ($attempt * 2)
    }
  }
}