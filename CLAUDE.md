# CLAUDE.md – Fitness Tracker

Eigene App für das Armband WHOOP 4.0, ohne Abo und ohne Cloud: Sie lädt die Daten per Bluetooth aufs iPhone, speichert sie dort und wertet sie aus. Für den eigenen Gebrauch, als native iOS-App.

## Tech-Stack

- **Native iOS-App** unter `ios/`: Swift 6 (`SWIFT_VERSION` 6.0), SwiftUI, Core Bluetooth, Ziel iOS 18. Keine Abhängigkeiten in der App.
- Das Xcode-Projekt erzeugt **XcodeGen** 2.49.0 (feste Version mit Prüfsumme, nur im Build) aus `ios/project.yml`. Projektdatei und `Info.plist` liegen nicht im Repo.
- Build: GitHub Actions auf macOS (`.github/workflows/ios.yml`), unsignierte `.ipa`, Workflow startet nur von Hand. Installiert wird per iloader (PC, Kabel) mit kostenloser Apple-ID, SideStore erst wieder nach einem offiziellen Fix, siehe `docs/ios-installation.md`.
- **Logik gehört in das Paket `ios/Packages/BandKit`** (Protokoll, Sync-Ablauf, Speicherformat, Auswertungen). Es nutzt keine Apple-Frameworks außer Foundation und muss unter Linux bauen. Getestet wird lokal in Docker (offizielles Image `swift:6.3.3-noble` plus SQLite-Header, `scripts/swift.Dockerfile`) und in CI.
- Die App-Schicht in `ios/App/` (SwiftUI, Core Bluetooth) bleibt dünn. Sie lässt sich nur in CI kompilieren, weil es lokal kein iOS-SDK gibt.
- Speicher der iOS-App: SQLite über die System-Bibliothek (WAL, `synchronous=FULL`), von Backups ausgenommen. Export als NDJSON mit gzip (zlib), Format `fitness-app-export` (Version 1): je Zeile ein JSON-Objekt, zuerst `header`, dann `session` je Sitzung, dann `notification` je Originalpaket. Ältere Exporte mit dem Formatnamen `whoop-app-export` haben dieselben `notification`-Zeilen und bleiben lesbar.
- Hardware: WHOOP 4.0, Protokoll siehe `docs/protokoll.md`.
- Tests: Swift Testing für BandKit.

## Befehle

- Starten: iOS-App nur auf dem iPhone nach dem Build in CI.
- Tests BandKit: `scripts/swift-test.sh` (einzeln: `scripts/swift-test.sh --filter <Test oder Suite>`)
- Lint / Typecheck: kein eigener Linter. Die Typprüfung für BandKit macht `scripts/swift-test.sh`, für `ios/App/` nur der Build in CI.
- Build: GitHub Actions, Workflow „iOS“, startet nur von Hand und nur durch den Menschen.
- Feld-Check der Rohdaten: `scripts/feldcheck.sh <export.ndjson.gz>`, Exportdatei außerhalb des Repos.
- Schlaf-Check eigener Nächte: `scripts/schlafcheck.sh <export.ndjson.gz> [notizen.csv]`, beide Dateien außerhalb des Repos.

## Architektur-Leitplanken

- **Alle Daten bleiben auf dem Gerät.** Kein Server, keine Cloud, keine Analytics, keine externen Skripte oder Fonts. In der iOS-App gibt es keine Netzwerk-APIs (`URLSession`, `Network` und Ähnliches).
- **Befehle ans Armband nur über die Whitelist**: das `enum Command` in `ios/Packages/BandKit/Sources/BandKit/Commands.swift`. Reboot, Firmware, Ship Mode, Force Trim und ähnliche Befehle werden nie aufgenommen.
- **Erst speichern, dann quittieren:** Ein Block wird erst quittiert, wenn seine Originalpakete in SQLite committet sind.
- Der Handshake läuft genau einmal pro Verbindung.
- Originalpakete werden unverändert gespeichert, damit sich Auswertungen später neu berechnen lassen.
- Protokollwissen aus fremden Projekten nur als Wissen übernehmen, nie deren Code (wearable hat keine Lizenz).
- Protokoll-Logik (`ios/Packages/BandKit`) bleibt frei von Plattform-APIs und wird mit Tests abgedeckt.
- Werte sind eigene Näherungen, keine medizinischen Messwerte. Keine Erkennung von Rhythmusstörungen.

Begründungen und Abläufe: [docs/protokoll.md](docs/protokoll.md) (Bluetooth-Protokoll), [docs/berechnungsgrundlagen.md](docs/berechnungsgrundlagen.md) (Auswertungen und Quellen), [docs/oberflaeche.md](docs/oberflaeche.md) (Oberfläche und abgeleitete Daten).

## Arbeitsweise

- Bei fehlender oder uneindeutiger Vorgabe **nachfragen statt annehmen**. Bei Unsicherheit über projekt- oder framework-spezifische Interna erst in Code oder Doku nachschlagen, **nicht raten**.
- Vor größeren Änderungen (mehr als drei Dateien, neues Feature, unklarer Weg) erst einen **Plan** vorschlagen (Plan-Mode), dann in kleinen Commits umsetzen.
- **Kleinster Diff**, der die Aufgabe löst. Kein Aufräumen nebenan, keine spekulativen Abstraktionen. Vorhandene Muster im Projekt nachahmen.
- **Erst lokal kompilieren, dann CI:** Bevor ein Stand als bereit für einen Build in GitHub Actions gemeldet wird, muss `scripts/swift-test.sh` lokal grün sein. Für Code in `ios/App/`, den lokal niemand kompilieren kann, wird das ausdrücklich dazugesagt.
- **Neue Abhängigkeiten nur nach Freigabe**, mit fester Version, nur etablierte und gepflegte Pakete. Ein Paket mit einer Handvoll Stars kommt nicht in Auth-, Zahlungs- oder Datenpfade.
- **Deployments löst ausschließlich der Mensch aus.** Claude bereitet vor (Skripte, Doku, Checklisten), triggert aber nichts.
- Doku **in derselben Iteration** wie den Code nachziehen: `README.md` für Einrichtung und Befehle, `docs/` für Konzept und Features, `CHANGELOG.md` je Version.
- Review-Funde, die nicht sofort behoben werden, kommen nach `docs/offene-funde.md`.
- Übrig gebliebene Vorlagen-Kommentare (PFLICHT/OPTIONAL), die längst durch echten Inhalt ersetzt sind: **deutlich warnen** und in einem **separaten Commit** entfernen.

## Tempo und Effizienz

- Gezielt suchen statt ganze Verzeichnisse oder große Dateien zu lesen.
- Unabhängige Tool-Calls parallel ausführen. Gerade geschriebene Dateien nicht erneut lesen.
- Knapp berichten: was geändert wurde, wie geprüft, was offen ist.

## Definition of Done

1. Betroffene Tests laufen, neue Logik hat einen Test. Bei Bugs zuerst ein Test, der den Fehler zeigt.
2. Lint und Typecheck ohne neue Fehler.
3. Eigenen Diff gelesen: Randfälle, Fehlerpfade, Regressionen.
4. Keine Debug-Ausgaben, kein auskommentierter Code, keine ungenutzten Imports.
5. Was nicht geprüft werden konnte, ausdrücklich als ungeprüft nennen.

## Subagents

- Delegieren für breite Suchen, unabhängige Teilaufgaben ohne gemeinsame Dateien und ein Review mit frischem Kontext vor dem Merge.
- Nicht delegieren: eng gekoppelte Änderungen, Kleinkram, Design-Entscheidungen.
- Jeder Auftrag nennt Ziel, Dateien und Prüfweg. Ergebnisse von Subagents selbst am Diff prüfen.
- Zwei schreibende Agents nie auf denselben Dateien, parallel nur in eigenen Worktrees.

## Daten und Sicherheit

- Die App verarbeitet **Gesundheitsdaten**: Puls, RR-Intervalle, Bewegung und Schlaf aus dem Armband sowie das Profil mit Geschlecht, Geburtsjahr, Größe und Gewicht. Zugangsdaten oder Finanzdaten gibt es nicht.
- Gesundheitsdaten (Exporte, Mitschnitte) kommen nie ins Repo.
- Secrets nur in `.env` bzw. dem Schlüsselbund der Plattform, nie im Code oder in Commits.
- Keine echten persönlichen Daten in Tests, Fixtures oder Logs. Tests fassen nie echte Datenordner an.
- Eingaben an Systemgrenzen validieren, Ausgaben escapen, SQL nur parametrisiert.
- Sicherheitsauffälligkeiten aktiv melden, auch außerhalb der Aufgabe.

## Git

- **Bis 1.0.0 direkt auf `develop`**, ohne Feature-Branches und Merges (Micha, 20.12.2026). Releases gehen weiter nach `main`.
- Ab 1.0.0 Gitflow: Arbeit nur in Feature-Branches von `develop` aus, der Hauptbranch heißt `main`.
- Branches: `feature/<slug>`, der Slug beschreibt den Kern der Änderung (Umlaute meiden, keine Leerzeichen). Nach dem Merge löschen, lokal und auf GitHub.
- **Kleine Commits** auf Deutsch, Konvention `<Bereich>: <Änderung>`, z.B. `Rechnungen: Rundungsfehler beheben`.
- Commit-Messages enthalten **keine KI-Attributierung** und keine KI-Selbstverweise: kein `Co-Authored-By:`, `Generated with ...` oder Ähnliches.
- **Nie ohne ausdrückliche Anweisung mergen oder pushen**, nie direkt nach `main`.
- Vor dem Merge ein Code-Review (z.B. `/code-review`).

## Releases

- **Versionsnummern immer dreistellig** (`MAJOR.MINOR.PATCH`): Branch `release/1.1.0`, Tag `v1.1.0`, Überschrift im `CHANGELOG.md`, Commit-Messages.
- Ein Release erhöht standardmäßig die **Minor-Version**. Eine neue Major-Version nur auf ausdrücklichen Wunsch.
- **Vor jedem Release ein Security-Check** über alle Änderungen seit dem letzten Release (z.B. `/security-review`). Funde vor dem Release beheben oder bewusst dokumentieren.

## Sprache

- **Deutsch:** UI-Texte, Doku, Commits, Kommunikation.
- **Englisch:** Code (Klassen, Methoden, Variablen, DB-Spalten) und etablierte Fachbegriffe.
