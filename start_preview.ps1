# ============================================================================
# Start Preview - Einfacher Start des Preview-Systems
# ============================================================================

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "zeitcode - Preview Start" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Stelle sicher, dass wir im Projekt-Root laufen (wichtig, wenn Script aus anderer CWD gestartet wird)
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $scriptDir

# Prüfe ob PDFs existieren
$digitalPdf = "build/main_digital.pdf"
$printPdf = "build/main_print.pdf"

if (-not (Test-Path $digitalPdf) -or -not (Test-Path $printPdf)) {
    Write-Host "PDFs nicht gefunden. Kompiliere beide Versionen..." -ForegroundColor Yellow
    Write-Host ""

    # Robuste Kompilierung (digital + print) via compile_pdfs.ps1 (nutzt mode.tex)
    if (Test-Path ".\\compile_pdfs.ps1") {
        .\compile_pdfs.ps1 | Out-Host
    } else {
        throw "compile_pdfs.ps1 nicht gefunden."
    }
}

Write-Host "PDFs gefunden!" -ForegroundColor Green
Write-Host "  Digital: $digitalPdf" -ForegroundColor Gray
Write-Host "  Print:   $printPdf" -ForegroundColor Gray
Write-Host ""

# Starte HTTP-Server für Preview (löst CORS-Probleme)
Write-Host "Starte Preview-Server..." -ForegroundColor Green
Write-Host ""

# Freien Port finden (WSL / andere Tools belegen gerne 8000/8001)
function Get-FreePort {
    param(
        [int]$StartPort = 8000,
        [int]$MaxPort   = 8030
    )
    for ($p = $StartPort; $p -le $MaxPort; $p++) {
        try {
            $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $p)
            $listener.Start()
            $listener.Stop()
            return $p
        } catch {
            continue
        }
    }
    throw "Kein freier Port im Bereich $StartPort-$MaxPort gefunden."
}

# Prüfe ob Python verfügbar ist
$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) {
    Write-Host "Fehler: Python nicht gefunden!" -ForegroundColor Red
    Write-Host "Bitte installiere Python oder öffne preview.html manuell über einen HTTP-Server." -ForegroundColor Yellow
    exit 1
}

# Stoppe alte Preview-Server (falls sie noch laufen)
$old = Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'preview_server\.py' }
foreach ($p in $old) {
    try { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue } catch {}
}

# Preview-Server starten (Port-Auto-Fallback) + Port-Datei schreiben
$portFile = "build\\preview_server_port.txt"
if (Test-Path $portFile) { Remove-Item -Force $portFile -ErrorAction SilentlyContinue }

# Server im Hintergrund starten (ohne Auto-Open, damit wir die URL kontrollieren)
$outLog = "build\\preview_server.out.log"
$errLog = "build\\preview_server.err.log"
Start-Process python `
  -ArgumentList @("preview_server.py", "--no-open", "--write-port-file", $portFile) `
  -WindowStyle Hidden `
  -RedirectStandardOutput $outLog `
  -RedirectStandardError $errLog `
  | Out-Null

# Warte auf Port-Datei (max 5s)
$port = $null
for ($i=0; $i -lt 50; $i++) {
    if (Test-Path $portFile) {
        $port = (Get-Content -LiteralPath $portFile -Raw).Trim()
        break
    }
    Start-Sleep -Milliseconds 100
}
if (-not $port) {
    Write-Host "Fehler: Preview-Server-Port konnte nicht ermittelt werden. Siehe $outLog / $errLog" -ForegroundColor Red
    exit 1
}

$urlPdf = "http://127.0.0.1:$port/preview.html"
$urlPng = "http://127.0.0.1:$port/preview_cursor.html"

# Render PNG-Previews (Cursor kann PDFs nicht zuverlässig anzeigen)
try {
    if (Test-Path ".\\tools\\render_previews.py") {
        python .\\tools\\render_previews.py --pdf build\\main_digital.pdf --out 'build\\preview_digital_p{page:03d}.png' --dpi 120 --max-pages 24 --tail-pages 6 | Out-Host
        python .\\tools\\render_previews.py --pdf build\\main_print.pdf   --out 'build\\preview_print_p{page:03d}.png'   --dpi 120 --max-pages 24 --tail-pages 6 | Out-Host
    }
} catch {
    Write-Host "Hinweis: PNG-Previews konnten nicht gerendert werden: $($_.Exception.Message)" -ForegroundColor Yellow
}

Write-Host "Preview-Server gestartet!" -ForegroundColor Green
Write-Host "Cursor-Preview (PNG) im Cursor-Browser oeffnen:" -ForegroundColor Cyan
Write-Host ""
Write-Host ("URL (PNG): {0}" -f $urlPng) -ForegroundColor Gray
Write-Host ("URL (PDF): {0}" -f $urlPdf) -ForegroundColor DarkGray

Write-Host ""
Write-Host "Hinweis: Kein externer Browser wird mehr automatisch geoeffnet." -ForegroundColor Green
Write-Host ""
Write-Host "Tipps:" -ForegroundColor Cyan
Write-Host "  - Nutze die Buttons oben zum Wechseln zwischen Digital/Print/Beide" -ForegroundColor Gray
Write-Host "  - Nutze 'Nebeneinander' oder 'Gestapelt' fuer verschiedene Ansichten" -ForegroundColor Gray
Write-Host "  - Klicke 'Aktualisieren' nach Aenderungen" -ForegroundColor Gray
Write-Host ""
Write-Host "Zum Neukompilieren: make both" -ForegroundColor Yellow
