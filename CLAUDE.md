# CLAUDE.md — Arbeitsregeln

## Tech-Stack

- **Native iOS-App** unter `ios/`: Swift 6, SwiftUI, Core Bluetooth, Ziel iOS 18. Keine Abhängigkeiten in der App.
- Das Xcode-Projekt erzeugt **XcodeGen** (feste Version mit Prüfsumme, nur im Build) aus `ios/project.yml`. Projektdatei und `Info.plist` liegen nicht im Repo.
- Build: GitHub Actions auf macOS (`.github/workflows/ios.yml`), unsignierte `.ipa`, Workflow startet nur von Hand. Installiert wird per iloader (PC, Kabel) mit kostenloser Apple-ID, SideStore erst wieder nach einem offiziellen Fix, siehe `docs/ios-installation.md`.
- **Logik gehört in das Paket `ios/Packages/BandKit`** (Protokoll, Sync-Ablauf, Speicherformat, Auswertungen). Es nutzt keine Apple-Frameworks außer Foundation und muss unter Linux bauen. Getestet wird lokal mit `scripts/swift-test.sh` (offizielles Docker-Image `swift` in fester Version plus SQLite-Header, `scripts/swift.Dockerfile`) und in CI. Tests mit Swift Testing.
- Die App-Schicht in `ios/App/` (SwiftUI, Core Bluetooth) bleibt dünn. Sie lässt sich nur in CI kompilieren, weil es lokal kein iOS-SDK gibt.
- **Übergangsweise** gibt es noch die Web-App unter `app/` (siehe folgende Punkte). Sie wird entfernt, sobald der Sync der nativen App im Vordergrund läuft und ein letzter Export aus Bluefy gesichert ist.
- Web-App in **Vanilla JavaScript** (ES-Module, JSDoc), HTML und CSS. **Kein Build-Schritt, keine Laufzeit-Abhängigkeiten.**
- Zielbrowser: **Bluefy auf dem iPhone** (Web Bluetooth). Safari kann kein Web Bluetooth.
- Hardware: WHOOP 4.0, Protokoll siehe `docs/protokoll.md`.
- Speicher der iOS-App: SQLite über die System-Bibliothek (WAL, `synchronous=FULL`), von Backups ausgenommen. Export als NDJSON mit gzip (zlib), Format `fitness-app-export`, Zeilen wie im Export der Web-App.
- Speicher der Web-App: IndexedDB im Browser. Export als NDJSON, gzip über das native `CompressionStream`.
- Tests: `node:test` (Node ab 22), Aufruf `npm test`.
- Hosting: GitHub Pages, veröffentlicht wird nur `app/`. Workflow startet nur von Hand.

## Architektur-Leitplanken

- **Alle Daten bleiben auf dem Gerät.** Kein Server, keine Cloud, keine Analytics, keine externen Skripte oder Fonts. Die Content-Security-Policy in `app/index.html` erzwingt das, sie wird nicht gelockert. In der iOS-App gibt es keine Netzwerk-APIs (`URLSession`, `Network` und Ähnliches).
- Gesundheitsdaten (Exporte, Mitschnitte) kommen nie ins Repo.
- **Befehle ans Armband nur über die Whitelist**: in Swift das `enum Command` in `ios/Packages/BandKit/Sources/BandKit/Commands.swift`, in der Web-App `app/js/protocol/commands.js`. Reboot, Firmware, Ship Mode, Force Trim und ähnliche Befehle werden nie aufgenommen.
- **Erst speichern, dann quittieren:** Ein Block wird erst quittiert, wenn seine Originalpakete committet sind (iOS-App: SQLite, Web-App: IndexedDB).
- Der Handshake läuft genau einmal pro Verbindung.
- Originalpakete werden unverändert gespeichert, damit sich Auswertungen später neu berechnen lassen.
- Protokollwissen aus fremden Projekten nur als Wissen übernehmen, nie deren Code (wearable hat keine Lizenz).
- Protokoll-Logik (`ios/Packages/BandKit`, in der Web-App `app/js/protocol/`) bleibt frei von Plattform-APIs und wird mit Tests abgedeckt.
- Werte sind eigene Näherungen, keine medizinischen Messwerte. Keine Erkennung von Rhythmusstörungen.

## Git

- Gitflow: Arbeit nur in Feature-Branches von `develop` aus; der Hauptbranch heißt `main`.
- Branch-Benennung: `feature/<Slug>` — der Slug beschreibt den Kern der Änderung, z. B. `feature/rechnungen-schnellerfassung` (deutsch oder englisch, Umlaute meiden, keine Leerzeichen).
- **Kleine Commits** mit aussagekräftiger Nachricht auf Deutsch; Konvention: `<Bereich>: <Änderung>`, z. B. `Rechnungen: Rundungsfehler bei automatischer Erstellung beheben`.
- Commit-Messages enthalten **keine KI-Attributierung** und **keine KI-Selbstverweise**: kein `Co-Authored-By:`, `Authored-By:`, `Generated with...`, `Claude-Session:`, etc. (gilt für alle KI-Tools; Eigenwerbung ist verboten)
- **Nie ohne explizite menschliche Anweisung mergen oder pushen**; nie direkt nach `main`.
- Vor dem Merge ein Code-Review durchführen (z. B. `/code-review` oder CodeRabbit).
- **Versionsnummern haben immer drei Segmente** nach Semantic Versioning (`MAJOR.MINOR.PATCH`), z. B. `1.0.0`, `1.1.0` oder `1.0.1` — nie verkürzt wie `1.0`. Das gilt überall: Release-Branch `release/1.1.0`, Tag `v1.1.0`, Überschrift im `CHANGELOG.md`, Commit-Messages.
- **Ein Release erhöht standardmäßig die Minor-Version** (z. B. `1.1.0` → `1.2.0`). Eine neue **Major-Version** (z. B. `2.0.0`) entsteht nur auf ausdrücklichen menschlichen Wunsch.
- **Vor jedem Release einen Security-Check** über alle Änderungen seit dem letzten Release durchführen (z. B. `/security-review`); Funde werden vor dem Release behoben oder bewusst dokumentiert.

## Arbeitsweise

- Bei fehlender oder uneindeutiger Vorgabe **nachfragen statt annehmen**; bei Unsicherheit über projekt- oder framework-spezifische Interna erst in Code bzw. Doku nachschlagen — **nicht raten**. Vor dem Bauen erst einen **Plan** vorschlagen (Plan-Mode), dann in kleinen Commits umsetzen.
- **Erst lokal kompilieren, dann CI:** Bevor ein Stand als bereit für einen Build in GitHub Actions gemeldet wird, muss `scripts/swift-test.sh` lokal grün sein. Für Code in `ios/App/`, den lokal niemand kompilieren kann, wird das ausdrücklich dazugesagt.
- Neue Abhängigkeiten nur nach menschlicher Freigabe; feste Versionsnummern; nur etablierte, gepflegte Open-Source-Pakete. Ein Paket mit einer Handvoll GitHub-Stars kommt nicht in den Auth- oder Zahlungs-Pfad.
- **Deployments löst ausschließlich der Mensch aus.** Die KI bereitet vor (Skripte, Doku, Checklisten), triggert aber kein Deployment.
- Stößt du beim Arbeiten auf übrig gebliebene Vorlagen-Kommentare (PFLICHT-/OPTIONAL-Anweisungen), die längst durch echten Inhalt ersetzt sind: den Nutzer mit einer **deutlichen Warnung** darauf hinweisen und die Platzhalter in einem **separaten Commit** entfernen.
- Doku **in derselben Iteration** wie den Code nachziehen: `README.md` für Einrichtung und Befehle, `docs/` für Konzept, Datenmodell, Feature-Dokus und die Deployment-Checkliste.

## Sprache

- **Deutsch:** UI-Texte, E-Mails, Doku, Commits, Kommunikation.
- **Englisch:** Code (Klassen, Methoden, Variablen, DB-Spalten) sowie etablierte Fachbegriffe.





