# WHOOP Ersatz-App

App, die die Daten eines WHOOP 4.0 per Bluetooth abholt und auf dem iPhone auswertet. Kein Server, keine Cloud: Die Daten bleiben auf dem iPhone.

Aktueller Stand:
- **Native iOS-App** (`ios/`), Schritt 1: Grundgerüst, Build in GitHub Actions, Installation per SideStore. Bluetooth, Sync im Hintergrund und Auswertung folgen. Das Ziel: Der Sync läuft im Hintergrund, während das iPhone gesperrt ist.
- **Web-App für Bluefy** (`app/`), Phase 1 – Verbindungstest. Sie kann koppeln, den Akku lesen, den Handshake fahren und einen Probe- oder Voll-Download ausführen. Sie bleibt nur, bis die native App im Vordergrund synchronisiert.

## Aufbau

```
ios/                 native iOS-App (Swift, SwiftUI)
  project.yml        XcodeGen-Spezifikation, daraus entsteht beim Build das Xcode-Projekt
  App/               Quellcode der App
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
docs/                Protokoll, Testanleitung, Berechnungsgrundlagen, Mockup, Deployment-Checkliste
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

Lokal gibt es keinen Mac und keinen Swift-Compiler. Gebaut wird in GitHub Actions: **Actions → „iOS“ → „Run workflow“**, Branch wählen. Das Ergebnis ist eine unsignierte `.ipa` unter „Artifacts“. SideStore signiert und installiert sie auf dem iPhone. Die Anleitung steht in [docs/ios-installation.md](docs/ios-installation.md).

## Deployment

Deployments löst ausschließlich der Mensch aus, siehe [docs/deployment-checkliste.md](docs/deployment-checkliste.md). Beide Workflows (`ios.yml`, `pages.yml`) starten nur von Hand.

## Doku

- [docs/protokoll.md](docs/protokoll.md): Bluetooth-Protokoll des WHOOP 4.0, soweit bekannt
- [docs/phase-1-verbindungstest.md](docs/phase-1-verbindungstest.md): Testanleitung und Vorlage für die Ergebnisse
- [docs/berechnungsgrundlagen.md](docs/berechnungsgrundlagen.md): welche Werte die App berechnet, wissenschaftliche Grundlage und Richtwerte
- [docs/mockup.html](docs/mockup.html): Entwurf der Oberfläche mit Beispielwerten, im Browser zu öffnen
- [docs/ios-installation.md](docs/ios-installation.md): SideStore einrichten, App installieren und wöchentlich erneuern
- [docs/deployment-checkliste.md](docs/deployment-checkliste.md): Ablauf für den iOS-Build und für GitHub Pages
