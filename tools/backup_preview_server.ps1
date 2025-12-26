# ============================================================================
# Backup Preview-Server (Lockbox)
# - Sichert alle Preview-relevanten Dateien in backups/preview_server/<timestamp>/
# - Erstellt zusätzlich ein ZIP-Archiv für schnellen Restore
# ============================================================================

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projDir = Split-Path -Parent $scriptDir
Set-Location -LiteralPath $projDir

$ts = Get-Date -Format "yyyyMMdd-HHmmss"
$outDir = Join-Path $projDir ("backups\\preview_server\\{0}" -f $ts)
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$files = @(
  "preview_server.py",
  "preview.html",
  "preview_cursor.html",
  "start_preview.ps1",
  "start_preview_simple.ps1",
  "build_and_preview.ps1",
  "CORS_FIX.md",
  "TROUBLESHOOTING.md",
  "tools\\render_previews.py"
)

foreach ($f in $files) {
  $src = Join-Path $projDir $f
  if (Test-Path -LiteralPath $src) {
    $dst = Join-Path $outDir $f
    $dstDir = Split-Path -Parent $dst
    New-Item -ItemType Directory -Force -Path $dstDir | Out-Null
    Copy-Item -LiteralPath $src -Destination $dst -Force
  } else {
    Write-Host "WARN: Datei fehlt (übersprungen): $f" -ForegroundColor Yellow
  }
}

# ZIP
$zipPath = Join-Path $outDir "preview_server_lockbox.zip"
if (Test-Path -LiteralPath $zipPath) { Remove-Item -Force $zipPath }
Compress-Archive -Path (Join-Path $outDir "*") -DestinationPath $zipPath -Force

Write-Host ""
Write-Host "OK: Lockbox erstellt" -ForegroundColor Green
Write-Host "Ordner: $outDir" -ForegroundColor Gray
Write-Host "ZIP:    $zipPath" -ForegroundColor Gray
Write-Host ""
Write-Host "Restore (manuell): ZIP entpacken und Dateien in den Projektroot zurückkopieren." -ForegroundColor Cyan


