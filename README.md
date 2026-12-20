# Fitness Tracker

App, die die Daten eines WHOOP 4.0 per Bluetooth abholt und auf dem iPhone auswertet. Kein Server, keine Cloud: Die Daten bleiben auf dem iPhone.

Aktueller Stand:
- **Native iOS-App** (`ios/`), Version 0.6.0: Vier Bereiche (Heute, Schlaf, Verlauf, Armband) mit schwebender Tab-Leiste und Einstellungen für Profil und Ziele. Echt ist auf Heute die Karte „Puls heute“: Die App leitet nach jedem Sync den Puls je Sekunde aus den gespeicherten Rohdaten ab und zeigt Minutenwerte, das Mittel je Stunde sowie Tief, Mittel und Hoch des Tages. Die übrigen Karten sowie Schlaf und Verlauf zeigen noch Beispielwerte und sind so markiert. Echt sind außerdem der Armband-Bildschirm und das Profil. Der Sync aus Schritt 4 läuft unverändert: Die App bleibt von selbst mit dem Armband verbunden und lädt im Hintergrund alle 15 bis 20 Minuten, auch bei gesperrtem iPhone. Jeder Block wird erst in SQLite gespeichert und dann quittiert. Probe und Voll-Download von Hand stehen unter „Diagnose“. Build in GitHub Actions, Installation per iloader.
- **Web-App für Bluefy** (`app/`), Phase 1 – Verbindungstest. Sie kann koppeln, den Akku lesen, den Handshake fahren und einen Probe- oder Voll-Download ausführen. Sie bleibt nur, bis die native App im Vordergrund synchronisiert.

## Aufbau

```
ios/                 native iOS-App (Swift, SwiftUI)
  project.yml        XcodeGen-Spezifikation, daraus entsteht beim Build das Xcode-Projekt
  App/               App-Schicht, bewusst dünn
    BLE/             Core Bluetooth: suchen, verbinden, schreiben, Benachrichtigungen
    Model/           Zustand und Aktionen, Profilspeicher
    Design/          Farben, Schrift, Karten, Bedienelemente, Diagramme
    Views/           Bildschirme in SwiftUI
    Sample/          Beispielwerte, bis die Auswertung steht
  Packages/BandKit/  Logik ohne Apple-Frameworks: Protokoll, Sync, Speicher, Auswertung, Prüfprogramm fieldcheck
scripts/
  swift-test.sh      testet BandKit lokal in Docker (offizielles Swift-Image plus SQLite-Header)
  swift.Dockerfile   das Image dazu, wird beim ersten Aufruf gebaut
  feldcheck.sh       prüft die Rohdaten eines Exports und gibt nur Zusammenfassungen aus
.github/workflows/
  ios.yml            Build der unsignierten .ipa, startet nur von Hand
  pages.yml          Veröffentlichung der Web-App, startet nur von Hand
app/                 die Web-App, wird 1:1 auf GitHub Pages veröffentlicht
  index.html         Testseite
  css/app.css
  js/app.js          Oberfläche
  js/ble.js          Web-Bluetooth-Verbindung
  js/session.js      Koppeln, Handshake, Download, Messwerte
  js/store.js        IndexedDB
  js/export.js       Export als NDJSON (gzip)
  js/protocol/       Frames, CRC, Fragmente, Befehle, Metadata
tests/               Tests mit node:test
docs/                Protokoll, Testanleitungen, Berechnungsgrundlagen, Oberfläche, Mockup, Deployment-Checkliste
```

Kein Build-Schritt, keine Abhängigkeiten. Node wird nur für die Tests gebraucht.

## Befehle

Tests (Node ab 22):

```bash
npm test
```

Testseite lokal ansehen, ohne Armband:

```bash
python3 -m http.server 8000 --directory app
```

Danach `http://localhost:8000` öffnen. Web Bluetooth funktioniert auf `localhost` in Chrome für Desktop. Auf dem iPhone braucht es HTTPS, also GitHub Pages.

## iOS-App bauen und installieren

Die Logik in `ios/Packages/BandKit` lässt sich lokal kompilieren und testen. Dafür braucht es nur Docker:

```bash
scripts/swift-test.sh
```

Beim ersten Aufruf baut das Skript aus `scripts/swift.Dockerfile` ein lokales Image: das offizielle Image `swift:6.3.3-noble` plus `libsqlite3-dev`, weil BandKit unter Linux die SQLite-Header braucht. Dafür ist einmal Netz nötig. Die Tests selbst laufen ohne Netz (`--network none`). Ändert sich das Dockerfile, baut das Skript das Image neu.

Feld-Check der Rohdaten aus einem Export der App (Datei außerhalb des Repos ablegen, siehe [docs/feldcheck.md](docs/feldcheck.md)):

```bash
scripts/feldcheck.sh ~/Exporte/fitness-export.ndjson.gz
```

Die App selbst braucht das iOS-SDK, und das gibt es nur auf macOS. Gebaut wird sie deshalb in GitHub Actions: **Actions → „iOS“ → „Run workflow“**, Branch wählen. Das Ergebnis ist eine unsignierte `.ipa` unter „Artifacts“. iloader signiert sie auf dem PC und installiert sie per Kabel auf dem iPhone. SideStore wäre der Weg ohne PC, die Anmeldung dort ist aber zurzeit kaputt. Die Anleitung steht in [docs/ios-installation.md](docs/ios-installation.md).

## Deployment

Deployments löst ausschließlich der Mensch aus, siehe [docs/deployment-checkliste.md](docs/deployment-checkliste.md). Beide Workflows (`ios.yml`, `pages.yml`) starten nur von Hand.

## Doku

- [docs/fahrplan.md](docs/fahrplan.md): wie es weitergeht, Etappen bis 1.0.0 und was wovon abhängt
- [docs/etappe-1-grundlage-und-oberflaeche.md](docs/etappe-1-grundlage-und-oberflaeche.md): Plan für Etappe 1, Grundlage aufräumen und Oberfläche „Höhenluft“ (0.7.0)
- [docs/protokoll.md](docs/protokoll.md): Bluetooth-Protokoll des WHOOP 4.0, soweit bekannt
- [docs/phase-1-verbindungstest.md](docs/phase-1-verbindungstest.md): Testanleitung und Vorlage für die Ergebnisse (Web-App)
- [docs/schritt-3-sync-vordergrund.md](docs/schritt-3-sync-vordergrund.md): Sync im Vordergrund mit der nativen App, Testanleitung, Vorlage und Ergebnis
- [docs/schritt-4-sync-hintergrund.md](docs/schritt-4-sync-hintergrund.md): Sync im Hintergrund, Regeln für den automatischen Sync, Testanleitung und Ergebnisse
- [docs/berechnungsgrundlagen.md](docs/berechnungsgrundlagen.md): welche Werte die App berechnet, wissenschaftliche Grundlage und Richtwerte
- [docs/oberflaeche.md](docs/oberflaeche.md): Oberfläche der iOS-App, Farben, Bausteine, Bildschirme, was echt ist und was Beispielwert
- [docs/feldcheck.md](docs/feldcheck.md): Prüfprogramm für die Rohdaten eines Exports, was es ausgibt und was es ergeben hat
- [docs/offene-funde.md](docs/offene-funde.md): Funde aus Reviews und Prüfungen, die noch nicht behoben sind
- [docs/mockup.html](docs/mockup.html): Entwurf der Oberfläche mit Beispielwerten, im Browser zu öffnen
- [docs/ios-installation.md](docs/ios-installation.md): App mit iloader installieren und wöchentlich erneuern, Stand bei SideStore
- [docs/deployment-checkliste.md](docs/deployment-checkliste.md): Ablauf für den iOS-Build und für GitHub Pages
