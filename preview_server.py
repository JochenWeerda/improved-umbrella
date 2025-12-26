#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Einfacher HTTP-Server für Preview-System
Löst CORS-Probleme beim Laden lokaler PDFs
"""

import argparse
import http.server
import os
import socketserver
import sys
import webbrowser
from pathlib import Path

DEFAULT_PORT = 8000
PORT_RANGE = 30  # try DEFAULT_PORT..DEFAULT_PORT+PORT_RANGE

class CORSRequestHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        # CORS-Header hinzufügen
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS, HEAD')
        self.send_header('Access-Control-Allow-Headers', '*')
        self.send_header('Cache-Control', 'no-cache, no-store, must-revalidate')
        self.send_header('Pragma', 'no-cache')
        self.send_header('Expires', '0')
        super().end_headers()
    
    def do_HEAD(self):
        # HEAD-Requests für PDF-Prüfung unterstützen
        path = self.translate_path(self.path)
        if os.path.exists(path) and os.path.isfile(path):
            try:
                f = open(path, 'rb')
                self.send_response(200)
                self.send_header("Content-type", self.guess_type(path))
                fs = os.fstat(f.fileno())
                self.send_header("Content-Length", str(fs[6]))
                # Last-Modified Header für Change-Detection
                import email.utils
                self.send_header("Last-Modified", email.utils.formatdate(fs[9], usegmt=True))
                self.end_headers()
                f.close()
            except Exception as e:
                self.send_error(500, str(e))
        else:
            self.send_error(404, f"File not found: {self.path}")
    
    def log_message(self, format, *args):
        # Zeige alle Requests für Debugging
        if args[1] != '200' or 'pdf' in args[2].lower():
            print(f"{args[0]} - {args[1]} - {args[2]}")

def main():
    parser = argparse.ArgumentParser(description="zeitcode Preview-Server (CORS + no-cache)")
    parser.add_argument("--port", type=int, default=None, help="Port fest setzen (sonst Auto-Fallback)")
    parser.add_argument("--no-open", action="store_true", help="Browser nicht automatisch öffnen")
    parser.add_argument(
        "--write-port-file",
        default="build/preview_server_port.txt",
        help="Schreibt den gewählten Port in diese Datei (für Automationen)",
    )
    args = parser.parse_args()

    # Wechsle ins Projekt-Verzeichnis
    script_dir = Path(__file__).parent.absolute()
    os.chdir(script_dir)
    
    # Debug: Zeige aktuelles Verzeichnis
    print("=" * 50)
    print("zeitcode Preview-Server")
    print("=" * 50)
    print(f"Server-Verzeichnis: {os.getcwd()}")
    
    # Prüfe Dateien
    preview_file = Path('preview.html')
    digital_pdf = Path('build/main_digital.pdf')
    print_pdf = Path('build/main_print.pdf')
    
    print(f"\nDateien:")
    print(f"  - preview.html: {preview_file.exists()}")
    print(f"  - main_digital.pdf: {digital_pdf.exists()}")
    print(f"  - main_print.pdf: {print_pdf.exists()}")
    
    desired_port = args.port
    if desired_port is None:
        env_port = os.environ.get("ZC_PREVIEW_PORT")
        desired_port = int(env_port) if env_port and env_port.isdigit() else DEFAULT_PORT

    selected_port = None
    last_err = None

    # Prüfe ob Port verfügbar ist (Auto-Fallback)
    host = "127.0.0.1"
    for p in [desired_port] + list(range(DEFAULT_PORT, DEFAULT_PORT + PORT_RANGE + 1)):
        try:
            with socketserver.TCPServer((host, p), CORSRequestHandler) as httpd:
                selected_port = p
                preview_url = f"http://{host}:{selected_port}/preview.html"

                # Port-Datei schreiben (damit Skripte den richtigen Port kennen)
                try:
                    port_file = Path(args.write_port_file)
                    port_file.parent.mkdir(parents=True, exist_ok=True)
                    port_file.write_text(str(selected_port), encoding="utf-8")
                except Exception:
                    # nicht fatal
                    pass

                print(f"\nServer läuft auf: http://{host}:{selected_port}")
                print(f"Preview: {preview_url}")
                print(f"ZC_PREVIEW_PORT={selected_port}")
                print("")
                print("Drücke Ctrl+C zum Beenden")
                print("=" * 50)
                print("")

                if not args.no_open:
                    webbrowser.open(preview_url)

                httpd.serve_forever()
                return
        except OSError as e:
            last_err = e
            continue

    # Wenn wir hier landen, war kein Port verfügbar
    if last_err is not None and getattr(last_err, "errno", None) == 10048:
        print(f"Fehler: Kein freier Port im Bereich {DEFAULT_PORT}-{DEFAULT_PORT + PORT_RANGE} verfügbar.")
    else:
        print(f"Fehler: {last_err}")
    sys.exit(1)

if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\n\nServer wird beendet...")
        raise SystemExit(0)
