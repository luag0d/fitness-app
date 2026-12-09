# WHOOP Ersatz-App

Web-App, die die Daten eines WHOOP 4.0 per Web Bluetooth im iPhone-Browser Bluefy abholt und auf dem Gerät auswertet. Kein Server, keine Cloud: Die Daten bleiben auf dem iPhone.

Aktueller Stand: **Phase 1 – Verbindungstest.** Die App kann koppeln, den Akku lesen, den Handshake fahren und einen Probe- oder Voll-Download ausführen. Dabei misst sie Dauer und Datenmenge, speichert alle Originalpakete in IndexedDB und exportiert sie als Datei.

## Aufbau

```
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

## Deployment

Deployments löst ausschließlich der Mensch aus, siehe [docs/deployment-checkliste.md](docs/deployment-checkliste.md). Der Workflow `.github/workflows/pages.yml` startet nur von Hand.

## Doku

- [docs/protokoll.md](docs/protokoll.md): Bluetooth-Protokoll des WHOOP 4.0, soweit bekannt
- [docs/phase-1-verbindungstest.md](docs/phase-1-verbindungstest.md): Testanleitung und Vorlage für die Ergebnisse
- [docs/berechnungsgrundlagen.md](docs/berechnungsgrundlagen.md): welche Werte die App berechnet, wissenschaftliche Grundlage und Richtwerte
- [docs/mockup.html](docs/mockup.html): Entwurf der Oberfläche mit Beispielwerten, im Browser zu öffnen
- [docs/deployment-checkliste.md](docs/deployment-checkliste.md): Ablauf für GitHub Pages
