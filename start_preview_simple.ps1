# ============================================================================
# Start Preview - Einfacher Start (ohne Server, falls HTTP-Server nicht gewünscht)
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
    
    # Versuche Makefile
    $hasMake = Get-Command make -ErrorAction SilentlyContinue
    if ($hasMake) {
        make both 2>&1 | Out-Null
    } else {
        Write-Host "Bitte kompiliere die PDFs manuell in deinem LaTeX-Editor." -ForegroundColor Yellow
    }
}

Write-Host "PDFs gefunden!" -ForegroundColor Green
Write-Host "  Digital: $digitalPdf" -ForegroundColor Gray
Write-Host "  Print:   $printPdf" -ForegroundColor Gray
Write-Host ""

# Starte HTTP-Server
Write-Host "Starte Preview-Server (löst CORS-Probleme)..." -ForegroundColor Green
Write-Host ""

$python = Get-Command python -ErrorAction SilentlyContinue
if ($python) {
    # Freien Port finden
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

    $portFile = "build\\preview_server_port.txt"
    if (Test-Path $portFile) { Remove-Item -Force $portFile -ErrorAction SilentlyContinue }
    $outLog = "build\\preview_server.out.log"
    $errLog = "build\\preview_server.err.log"
    Start-Process python -ArgumentList @("preview_server.py", "--no-open", "--write-port-file", $portFile) -RedirectStandardOutput $outLog -RedirectStandardError $errLog

    $port = $null
    for ($i=0; $i -lt 50; $i++) {
        if (Test-Path $portFile) {
            $port = (Get-Content -LiteralPath $portFile -Raw).Trim()
            break
        }
        Start-Sleep -Milliseconds 100
    }
    if (-not $port) { throw "Preview-Port nicht gefunden. Siehe $outLog / $errLog" }

    $urlPng = "http://127.0.0.1:$port/preview_cursor.html"
    $urlPdf = "http://127.0.0.1:$port/preview.html"

    Write-Host "Preview-Server gestartet!" -ForegroundColor Green
    Write-Host "URL (PNG): $urlPng" -ForegroundColor Gray
    Write-Host "URL (PDF): $urlPdf" -ForegroundColor DarkGray
} else {
    Write-Host "Python nicht gefunden. Oeffne preview.html manuell:" -ForegroundColor Yellow
    Write-Host "  - Nutze einen HTTP-Server (z.B. VS Code Live Server)" -ForegroundColor Gray
    Write-Host "  - Oder installiere Python und fuehre aus: python preview_server.py" -ForegroundColor Gray
    Write-Host ""
    
    # Versuche trotzdem zu öffnen (funktioniert möglicherweise nicht wegen CORS)
    $previewPath = Join-Path (Get-Location).Path "preview.html"
    Start-Process $previewPath
}

