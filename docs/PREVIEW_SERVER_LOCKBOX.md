## Ziel
Damit der Preview-Server (inkl. Cursor-PNG-Preview) bei einem zukünftigen Fehler **nicht neu geschrieben** werden muss, gibt es zwei Sicherungen:

1) **Lockbox-Backup** als ZIP (timestamped)  
2) **Git-Snapshot** im Projektordner (Commit + Tag)

## 1) Lockbox-Backup (ZIP)
Erstellt eine Kopie + ZIP unter `backups/preview_server/<timestamp>/`.

```powershell
.\tools\backup_preview_server.ps1
```

### Restore
- ZIP entpacken
- die enthaltenen Dateien in den Projektroot zurückkopieren (überschreiben)

## 2) Git-Snapshot (lokal im Projekt)
Wenn im Projektordner noch kein `.git` existiert:

```powershell
git init
git add preview_server.py preview_cursor.html start_preview.ps1 start_preview_simple.ps1 tools/render_previews.py
git commit -m "preview: lockbox snapshot"
git tag preview-server-v1
```

Optional danach Push zu GitHub (Remote musst du einmalig setzen).


