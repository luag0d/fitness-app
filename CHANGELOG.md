# Changelog

Versionen der iOS-App mit drei Stellen (`MAJOR.MINOR.PATCH`). Werte der App sind eigene Näherungen, keine medizinischen Messwerte. 0.7.0 ist das erste Release mit Tag. Die Versionen davor stehen hier nur knapp, sie lagen nur auf `develop`.

## 0.7.0 – 20.12.2026

Erstes Release. Grundlage aufgeräumt und neue Oberfläche „Höhenluft“ (Etappe 1, [Plan](docs/etappe-1-grundlage-und-oberflaeche.md)).

### Neu

- **Oberfläche „Höhenluft“** nach der Vorlage [docs/hoehenluft.html](docs/hoehenluft.html): Tinte und Papier, Serifenschrift, drei Landschaftsbilder als Titel.
  - Vier Seiten am unteren Rand: Übersicht, Tag, Nacht und Analyse.
  - Armband und Profil öffnen als helle Blätter aus der Kopfzeile. „Daten und Export“ und „Diagnose“ sind Unterseiten im Blatt Armband.
  - Der Armband-Knopf zeigt „Offline“, solange die App auf das Armband wartet.
- **Speicher und Export sichtbar:** Größe der Datenbank in MB und Datum des letzten vollständigen Exports. Nach 7 Tagen ohne Export steht „Export empfohlen“.
- „Puls heute“ zeigt an, wenn die App gespeicherte Daten noch nacharbeitet.
- Feld-Check (`scripts/feldcheck.sh`): Er zieht eine Stichprobe der Frames, damit auch Exporte über Wochen in den Speicher passen. Liegt der Export über einen Symlink im Repo, bricht er ab.
- Doku:
  - [Fahrplan bis 1.0.0](docs/fahrplan.md)
  - Ergebnis des Feld-Checks
  - [offene Funde](docs/offene-funde.md)
  - Berechnungsgrundlagen an den Studien gegengeprüft und berichtigt

### Geändert

- **Uhrzeit des Armbands:** Der Handshake sendet `SET_CLOCK` mit 9 Bytes. Damit stellt jede Verbindung die Uhr des Armbands auf die Zeit des iPhones.
- Abgeleitet werden nur noch Datensätze der bestätigten Formatversion 24.
- Kaputte Zeilen meldet der Export beim Lesen, statt sie zu überspringen.
- Texte nach dem Gegencheck berichtigt: „Schlaffenster“ statt „im Bett“, Belastung ohne „/ 100“, „Ruheumsatz“ statt „Grundumsatz“, kein Hinweis auf Hitze.
- Uhrzeiten zweistellig, Wochentage mittig unter den Punkten, Stundenachse zur vollen Stunde.
- `CLAUDE.md` nach neuer Vorlage gegliedert. `AGENTS.md` verweist nur noch auf `CLAUDE.md`.

### Sicherheit

- Security-Check über den ganzen Stand. Kein Fund mit hoher Schwere. Funde, die die App ändern, stehen in [docs/offene-funde.md](docs/offene-funde.md) und folgen nach dem Release.
- Build: Actions auf Commit-SHAs gepinnt, der Token bleibt nicht im Checkout.
- `.gitignore` schließt Exporte, Datenbanken, Notizen und `.env` aus.
- Seriennummer des Armbands und Uhrzeiten einzelner Tage aus der Doku entfernt, auch aus der Git-Historie.

### Entfernt

- Die Web-App mit Tests und dem Workflow für GitHub Pages. Ihr Code liegt in der Git-Historie. Die zuletzt veröffentlichte Seite bleibt online, bis sie in den Einstellungen des Repos abgeschaltet wird.

### Bekannt

- Echt sind „Puls heute“ und die Blätter. Alle anderen Karten zeigen Beispielwerte, deutlich als solche markiert.
- Offene Punkte stehen in [docs/offene-funde.md](docs/offene-funde.md).

## 0.6.0 – 10.12.2026

- „Puls heute“ mit echten Werten aus Pulswerten je Sekunde, die aus den Originalpaketen abgeleitet werden (Speicher-Schema 2).
- Datensätze mit RR-Intervallen aus den Rohdaten lesen.
- Neues Werkzeug: Feld-Check der Rohdaten aus einem Export.

## 0.5.0 – 10.12.2026

- Erste Oberfläche mit Tab-Leiste und den Bildschirmen Heute, Schlaf und Verlauf, mit Beispielwerten.
- Einstellungen mit Profil und Zielen. Aus dem Profil rechnet die App Maximalpuls, Pulsreserve und Grundumsatz.
- Datum und Zahlen auf Deutsch.

## 0.4.1 – 09.12.2026

- Sync im Hintergrund alle 15 statt 30 Minuten.

## 0.4.0 – 09.12.2026

- Sync im Hintergrund:
  - Bluetooth mit Wiederherstellung
  - automatischer Sync bei Verbindung, wenn die App in den Vordergrund kommt, bei Aktivität des Armbands und bei der Hintergrund-Aktualisierung
  - Schalter für den automatischen Sync und Liste der letzten Syncs

## 0.3.0 – 09.12.2026

- Native iOS-App statt Web-App:
  - Projekt mit XcodeGen
  - unsignierter Build in GitHub Actions
  - Installation per iloader
- BandKit in Swift mit Tests: Protokoll, Befehls-Whitelist, Sync mit einmaligem Handshake, Speicher in SQLite.
- Export als NDJSON mit gzip.
- Sync im Vordergrund mit Core Bluetooth und Messprotokoll.

## 0.2.0 – 06.12.2026

- Web-App für den Verbindungstest:
  - Zeiten je Block
  - Hochrechnung aus der Datensatzrate
  - Wake Lock

## 0.1.0 – 06.12.2026

- Web-App mit Web Bluetooth, die das Protokoll zum ersten Mal am Gerät prüft:
  - Frames mit CRC
  - Befehls-Whitelist
  - Speicher in IndexedDB
  - komprimierter Export
  - Testseite
  - Hosting auf GitHub Pages
