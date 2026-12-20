# Etappe 2: Tragezeit und Schlaf (0.8.0)

**Stand:** Plan vom 20.12.2026, von Micha freigegeben. Umsetzung in [fahrplan.md](fahrplan.md) nachgeführt.

## Context

0.7.0 läuft auf dem iPhone. Echt ist bisher nur der Puls, alles andere sind Beispielwerte. Etappe 2 ist die erste echte Auswertung (`docs/fahrplan.md`, Etappe 2): Aus der Lage des Armbands erkennt die App, wann es getragen wurde und wann Micha geschlafen hat. Die Seite Nacht zeigt dann echte Werte.

Grundlagen:
- Die Lage ist im Feld-Check bestätigt: 3 × float32 in g an Frame-Offset 40, 44, 48, nur Version 24, etwa einmal pro Sekunde. Der Betrag liegt nachts im Median bei 1,03 g.
- Hautkontakt trägt nicht. Die Tragezeit kommt aus den Lücken, weil das Armband abgelegt nichts aufzeichnet.
- Verfahren nach `docs/berechnungsgrundlagen.md` 4.1 bis 4.6:
  - Armwinkel nach van Hees 2015.
  - Schlaffenster nach van Hees 2018.
  - Gegenprobe über den Puls nach Perez-Pozuelo 2022.
  - Regelmäßigkeit mit SRI nach Phillips 2017 und der Streuung der Einschlafzeit.
- Abschnitt 4.2 verlangt ausdrücklich: vor allem anderen an eigenen Nächten prüfen, denn eine Messung pro Sekunde ist für das Verfahren nicht belegt.

Entscheidungen von Micha (20.12.):
- **Prüfung:** Micha notiert 5 bis 7 Nächte, ein Skript vergleicht am PC mit dem Export. Erst danach kommt die Seite Nacht.
- **Unsichere Nächte:** Sie werden nur markiert. Korrigieren lassen sie sich erst später.
- **Richtwert:** steht neben dem Schlafziel, 7 bis 9 h bzw. 7 bis 8 h ab 65. Abschnitt 8.5 wird angepasst.
- **Schlafeffizienz:** nur der Wert, ohne Einordnung.

Voraussetzung: Das Release 0.7.0 läuft getrennt davon, wenn Micha es anstößt. Etappe 2 zweigt von `develop` ab.

## Teil A: Lage je Sekunde (BandKit)

- `Bytes.swift`: `f32LE` neu.
- `Records.swift`:
  - `HistoricalRecord` liest die Lage (`acceleration: (x, y, z)?`) nur bei Version 24.
  - Test-Helfer in `RecordsTests.swift` setzen die Lage-Bytes, Payload-Index 33.
- `SQLiteStore.swift`, nach dem Muster von `heart_seconds` und `deriveHeartRates`:
  - Neue Tabelle `motion_seconds(unix PK, x, y, z)`. Die Werte stehen als Ganzzahl in 1/10.000 g. Das sind etwa 1,8 MB pro Tag, als REAL wären es rund 3,5 MB.
  - Jede Sekunde der Version 24 zählt, auch mit Puls 0. Das ist die Grundlage der Tragezeit.
  - `deriveMotion(limit:)` mit eigenem Fortsetzungspunkt `motion_seconds.resume` und eigenem `RecordReader`.
  - Die gemeinsame Schleife wird aus `deriveHeartRates` herausgezogen, damit sie nicht doppelt existiert.
  - `schemaVersion` steigt auf 3. `resetDerived` löscht auch die neuen Tabellen.
  - Abfrage `motionSamples(from:to:)`.
- Doppelte Sekunden: Es gilt der zuletzt gelesene Wert, wie beim Puls.
- Tests in `DeriveTests.swift`:
  - Fragmente
  - doppelt gelesene Sekunden
  - andere Version
  - inkrementell
  - Reset
  - Neustart
  - Schema 2 → 3

## Teil B: Tragezeit und Schlaf erkennen (BandKit, neue Datei `Sleep.swift`)

Reine Funktionen, ohne Datenbank, alle mit Tests an erzeugten Reihen.

1. **Tragezeit:**
   - Eine Lücke ohne Datensatz heißt „nicht getragen“.
   - Lücken bis 60 s gelten als getragen. Das ist eine eigene Festlegung, sie wird in Teil C geprüft.
   - Ergebnis: getragene Abschnitte je Tag.
2. **Armwinkel:**
   - Je Achse der Median über 5 Sekunden, nur über vorhandene Sekunden.
   - Daraus der Winkel `atan(z / √(x² + y²))` in Grad.
   - Dann das Mittel je 5-Sekunden-Epoche. Epochen ohne Daten bleiben `nil`.
3. **Schlaffenster (van Hees 2018):**
   - Betrag der Winkeländerung, darüber ein gleitender Median über 5 min.
   - Die Schwelle ist das 10. Perzentil × 15, je Tag von 12 bis 12 Uhr.
   - Die Schwelle wird ohne und mit Grenzen berechnet (0,13 bis 0,50°). Angewandt wird vorerst nur die Untergrenze 0,13°, wie in den offenen Funden vorgeschlagen.
   - Blöcke über 30 min behalten, Lücken unter 60 min zwischen ihnen überbrücken. Der längste Block ist das Fenster.
   - Endet das Fenster zwischen 11 und 12 Uhr, wird der Tag von 18 bis 18 Uhr neu gerechnet (Regel aus GGIR, offener Fund).
   - Lücken in den Daten sind nie Schlaf.
4. **Schlaf und Wach im Fenster (van Hees 2015):**
   - Schlaf ist jeder Abschnitt ab 5 min ohne Winkeländerung über 5°.
   - Daraus folgen Dauer, Wachzeit, Aufwachphasen über 5 min und Effizienz (4.1).
5. **Gegenprobe über den Puls (Perez-Pozuelo 2022):**
   - Grundlage sind Minutenwerte aus `HeartDay.minutes`.
   - Quantil 0,325 der 24 Stunden ab 15 Uhr, Median über 5 min, Blöcke ab 20 min, Lücken bis 90 min.
   - Die Ränder werden über die Streuung des Pulses (10 min, 6 Schläge/min) nachgeschärft.
   - **Unsicher** ist eine Nacht, wenn Einschlafen oder Aufwachen um mehr als 60 min abweicht. Eigene Festlegung, wird in Teil C geprüft.
6. **Regelmäßigkeit:**
   - Den SRI rechnet die App je Minute über gültige Paare, ab 120 Stunden gültiger Paare.
   - Tage mit mehr als 6 Stunden Lücke fallen heraus. Wachphasen unter 30 min zählen als Schlaf, wie im Paket sleepreg.
   - Die Streuung der Einschlafzeit ist die Standardabweichung der Stichprobe über die letzten 7 Nächte, ohne die Stufen nach Huang.
7. **Ergebnis `SleepNight`:**
   - Datum (Morgen des Aufwachens), Fenster, Segmente, Wachphasen, Lücken
   - Fenster aus dem Puls, Flag „unsicher“
   - Schwelle ohne und mit Begrenzung, Version des Verfahrens

## Teil C: Prüfung an eigenen Nächten (PC)

- Neues Werkzeug `Sources/sleepcheck/main.swift` nach dem Muster von `fieldcheck`:
  - liest den Export über `Exporter.forEachNotification`,
  - rechnet mit genau den Funktionen aus Teil A und B.
- `scripts/schlafcheck.sh <export.ndjson.gz> [notizen.csv]` funktioniert wie `feldcheck.sh`: Docker ohne Netz, Export nur lesend, keine Datei im Repo, Zeitzone des PCs.
- **Ausgabe je Nacht:**
  - Fenster aus der Lage und aus dem Puls
  - Dauer, Wachzeit, Aufwachen, Effizienz
  - Schwelle ohne und mit Grenzen, ob die 11-bis-12-Regel griff
  - Lücken und Tragezeit
  - Betrag der Lage in Ruhe, für die Frage nach einer Kalibrierung
- **Notizen von Micha:** eine CSV außerhalb des Repos mit Datum (Morgen), eingeschlafen, aufgewacht und abgelegt (Zeiträume, etwa Dusche oder Laden).
  - Das Skript zeigt je Nacht die Abweichung und zum Schluss die mittlere absolute Abweichung.
  - Es prüft auch, ob die Lücken zu den Ablegezeiten passen. Das ist der noch offene Punkt aus `docs/feldcheck.md`.
- **Danach:** Grenzen einstellen (Lückenbrücke, Unsicher-Grenze, Schwellengrenzen, eventuell Kalibrierung) und die Befunde in `docs/schlafcheck.md` festhalten.
  - Dort stehen nur Zusammenfassungen, keine Zeiten einzelner Nächte, denn das Repo ist öffentlich.
  - Gibt es ernste Abweichungen, zuerst Rückfrage an Micha, bevor die Oberfläche kommt.

## Teil D: Nächte zwischenspeichern und in die App bringen

- **BandKit:** Neue Tabelle `sleep_nights` (Datum PK, Version des Verfahrens, Ergebnis als JSON). Sie ist abgeleitet und jederzeit neu berechenbar.
  - Neu gerechnet werden die Nächte ab der ältesten Sekunde, die `deriveMotion` in diesem Lauf neu geschrieben hat.
  - Ändert sich die Version des Verfahrens, werden alle Nächte neu gerechnet.
  - Abfrage `sleepNights(from:to:)`.
  - Dazu Tests.
- **`AppModel.swift`:**
  - In `evaluate`, nach dem Puls: erst `deriveMotion` in Schritten, dann die Nächte.
  - Neue Zustände `lastNight`, `recentNights` und `regularity`.
  - „Schlaf wird berechnet“ wie bei „Pulswerte werden berechnet“.
  - Wie beim Puls: nie im Hintergrund.

## Teil E: Oberfläche

- **Nacht (`SleepView.swift`)** echt:
  - geschlafen, Effizienz (nur der Wert), Wachzeit, Aufwachen
  - Verlauf der Nacht aus den Segmenten (`SleepTimeline`) mit dem Schlaffenster
  - Schlafziel mit „Richtwert 7–9 h“ aus dem Geburtsjahr. Ab 65 steht 7–8 h, unter 18 oder ohne Geburtsjahr kein Richtwert.
  - Regelmäßigkeit mit den Fenstern der letzten 7 Nächte (`SleepWindowChart`), Streuung der Einschlafzeit und SRI, sobald genug Daten da sind.
  - Hinweis „unsicher“, wenn die Gegenprobe abweicht.
  - Leerzustände „Noch keine Nacht erkannt“ und „Schlaf wird berechnet“.
- **„Werte der Nacht“** (Ruhepuls, HRV, Atmung) bleiben bis Etappe 3 Beispielwerte, deutlich so markiert.
- **Kopfzeilen:**
  - Nacht: „Beispielwerte außer Schlaf“
  - Übersicht und Tag: „Beispielwerte außer Puls und Schlaf“
  - Analyse: Schlafdauer echt, Tage ohne Nacht als Lücke
- **Übersicht und Tag:** Schlaf von letzter Nacht echt.
- `SampleData`: Die Schlafwerte entfallen, soweit sie nicht mehr gebraucht werden.
- Version 0.8.0 in `ios/project.yml`.

## Teil F: Doku

- **`berechnungsgrundlagen.md`:**
  - In 2.4, 4.2 und 4.6 die eigenen Festlegungen: Lückenbrücke, Unsicher-Grenze, Untergrenze der Schwelle, Regel 11 bis 12 Uhr, SRI-Tage mit Lücke, Form der Standardabweichung.
  - 4.5 bleibt beim Richtwert. 8.5 sagt künftig, dass Schlaf das Geburtsjahr für den Richtwert nutzt.
- **`offene-funde.md`:**
  - Streichen, was entschieden ist: 11 bis 12 Uhr, SRI-Lücken, Richtwert Alter, Schlafeffizienz.
  - Schwellengrenzen und Kalibrierung nach dem Ergebnis von Teil C streichen oder fortschreiben.
  - Die Beispieldaten zur Einschlafzeit fallen mit `SampleData` weg.
- **Weitere Dateien:**
  - `oberflaeche.md`: Nacht echt, neue Zustände, Prüfliste.
  - `fahrplan.md`: Stand Etappe 2.
  - `README.md`: Befehl `scripts/schlafcheck.sh`.
  - `CHANGELOG.md` zum Release.

## Branches und Commits (klein, Deutsch, Autor luag0d, ohne KI-Hinweis)

`feature/schlaf-erkennen` (Teile A bis C):
- `Doku: Plan für Etappe 2`: dieser Plan als `docs/etappe-2-tragezeit-und-schlaf.md`, verlinkt aus `fahrplan.md` wie bei Etappe 1
- `Rohdaten: Lage aus den Datensätzen lesen`
- `Speicher: Lage je Sekunde ableiten`
- `Schlaf: Tragezeit und Armwinkel`
- `Schlaf: Schlaffenster und Schlaf im Fenster nach van Hees`
- `Schlaf: Gegenprobe über den Puls`
- `Schlaf: Regelmäßigkeit mit SRI und Streuung der Einschlafzeit`
- `Werkzeug: Schlaf-Check für Exporte`
- danach, mit Michas Nächten: `Schlaf: Grenzen nach eigenen Nächten` und `Doku: Schlaf-Check`

`feature/schlaf-oberflaeche` (Teile D bis F), erst nach Teil C:
- `Speicher: Nächte zwischenspeichern`
- `Auswertung: Schlaf in der App berechnen`
- `Oberfläche: Nacht mit echten Werten, Richtwert beim Schlafziel`
- `Oberfläche: Schlaf auf Übersicht, Tag und Analyse, Version 0.8.0`
- `Doku: Schlaf erkennen`

Vor jedem Merge ein Review mit frischem Kontext. Merge, Push und Release nur auf Michas Anweisung.

## Was Micha beiträgt

- Ab sofort 5 bis 7 Nächte notieren: Datum, eingeschlafen, aufgewacht, und wann das Armband ab war (Dusche, Laden).
- Danach ein Export auf den PC, außerhalb des Repos.
- Build und Prüfung auf dem iPhone nach Teil E.

## Prüfung

- Lokal: `scripts/swift-test.sh` grün, mit neuen Tests für Lage, Ableitung, Tragezeit, Winkel, Fenster, Schlaf im Fenster, Gegenprobe, SRI, Streuung und Zwischenspeicher. Die Verfahren werden an erzeugten Reihen mit bekannter Lösung geprüft: eine ruhige Nacht, Wachphasen, Lücken, Zeitumstellung, Fenster bis 11:30 Uhr.
- `scripts/schlafcheck.sh` über Michas Export, Vergleich mit den Notizen und mittlere absolute Abweichung beim Einschlafen und Aufwachen. Als Maßstab dienen die Laborwerte aus 4.2, etwa 20 bis 40 min.
- `swiftc -parse` für `ios/App/`. Typen prüft erst der Build in CI, den Micha startet.
- Auf dem iPhone:
  - Nacht mit echter letzter Nacht
  - „Schlaf wird berechnet“ beim ersten Start
  - Leerzustand
  - Übersicht, Tag und Analyse mit Schlaf
  - Richtwert beim Schlafziel
  - Hintergrund-Sync unverändert
  - Version 0.8.0
