# Etappe 1: Grundlage aufräumen und Oberfläche „Höhenluft“ (Version 0.7.0)

## Context

Etappe 0 ist abgeschlossen, 0.6.0 liegt auf `develop`. Seit dem 19.12. sind zwei Dinge dazugekommen:

- **Gegencheck der Berechnungsgrundlagen (20.12.):** `docs/berechnungsgrundlagen.md` ist an den Studien berichtigt, die Funde stehen in `docs/offene-funde.md`. Am Code wurde nichts geändert. Die Rechenfunde betreffen Code, den es noch nicht gibt: Schlaffenster, SRI, HRV-Bezug, TRIMP, Atemfrequenz und Kalorien. Sie bleiben den Etappen 2 bis 4. Mehrere Funde betreffen aber Texte der Oberfläche, die ohnehin neu gebaut wird.
- **Neue Vorlage `docs/hoehenluft.html` (20.12.):** neues Aussehen mit Papier- und Tintenfarben, Serifenschrift, drei Landschaftsbildern und flachen Abschnitten statt Karten. Die Tabs heißen Übersicht, Tag, Nacht und Analyse. Armband und Profil öffnen als helle Blätter aus der Kopfzeile. Die Beispielwerte sind dieselben wie in `SampleData.swift`, die Datenschicht bleibt also.

Dazu kommen die Punkte aus dem ersten Entwurf: Die Web-App wird entfernt, Speicher und letzter Export werden sichtbar, und 0.7.0 wird das erste richtige Release.

Entscheidungen von Micha:
- 19.12.: Kein letzter Export aus Bluefy, Reichweitentest zurückgestellt. Originalpakete werden nie gelöscht. Der Hinweis auf den letzten Export zeigt das Datum und wird nach 7 Tagen ohne vollständigen Export rot. Das Repo bleibt öffentlich, der Security-Check prüft auch die Doku auf persönliche Angaben.
- 20.12.: Texte, die der Gegencheck als falsch markiert, werden beim Umbau gleich berichtigt. Funde, die eine Entscheidung brauchen, bleiben offen. Die Bilder der Vorlage dürfen ins Repo und in die App. Aufräumen und Oberfläche erscheinen zusammen als 0.7.0. `AGENTS.md` verweist nur auf `CLAUDE.md`.

Zwei Feature-Branches von `develop`, nacheinander:
1. `feature/web-app-entfernen` (Teil A), klein, ohne Änderung an der App außer Kommentaren.
2. `feature/oberflaeche-hoehenluft` (Teile B bis D), Version 0.7.0.

## Teil A: Web-App entfernen

- Löschen: `app/`, `tests/*.test.js`, `package.json`, `.github/workflows/pages.yml`, Abschnitt „Node“ in `.gitignore`.
- **CLAUDE.md:** Stellen zur Web-App streichen, ohne eine Regel aufzuweichen. Das betrifft Einleitung, Tech-Stack (Bullet Web-App, `node:test`), Befehle (`http.server`, `npm test`) und die Leitplanken (CSP in `app/index.html`, `commands.js`, IndexedDB, `app/js/protocol/`). Das Exportformat wird eigenständig beschrieben: Zeilen `header`, `session`, `notification`. Alte Exporte mit `whoop-app-export` bleiben lesbar.
- **AGENTS.md:** nur noch ein Verweis. Alle Anweisungen stehen in `CLAUDE.md`, sie gelten für jeden Agenten, und „Claude“ steht dort für den jeweiligen Agenten. Kommt ins Repo.
- **README.md**, **docs/deployment-checkliste.md** (Abschnitt GitHub Pages raus, Hinweis zum Abschalten der Seite in den Einstellungen), **docs/protokoll.md** (Whitelist `commands.js`, 8-Byte-Form der Web-App in der Vergangenheit), **schritt-3/4**, **fahrplan.md** (Schritt 3a erledigt, Bluefy-Export entfällt). `phase-1-verbindungstest.md` bleibt als Geschichte und bekommt einen Satz zur Entfernung.
- Swift-Kommentare, die die Web-App als Vorbild nennen: `ios/App/BLE/BandCentral.swift:259`, `ios/Packages/BandKit/Sources/BandKit/Exporter.swift:3-8`. `ExportFormat.legacyNames` bleibt.
- Nebenbei: Die Uhr am 06.12. hat vermutlich die offizielle WHOOP-App gestellt, die laut `phase-1-verbindungstest.md` damals noch installiert war. Das kommt in `protokoll.md` und `feldcheck.md`.

## Teil B: Oberfläche nach „Höhenluft“

**Vorlage:** `docs/hoehenluft.html` kommt ins Repo und ersetzt `docs/mockup.html`. Der alte Entwurf bleibt in der Git-Historie.

**Aussehen** (`ios/App/Design/Theme.swift`):
- Farben aus der Vorlage: Tinte `#0c1c26`, Papier `#f8f2e8`, Glut `#ff6b45`, Himmel `#a1c9ff`, Grau `#a9bac5`, Linie Weiß mit 14 %, Bernstein `#f6cb84`, Schiefer `#56707f`, Blau `#8e91cd`. Nacht hat den Grund `#081621` und Himmel als Akzent. Die Blätter sind hell: Grund `#f7f3eb`, Text `#102330`, Akzent `#c13918`.
- `Topic` bleibt die einzige Quelle für Themenfarben, belegt wie in der Vorlage. Erholung, HRV, Schlaf und Atmung sind Himmel, Belastung, Bewegung und Puls sind Glut, Hinweise sind Bernstein.
- Schrift: Titel und große Werte in „Iowan Old Style“ (Systemschrift von iOS) über `Font.custom(_:size:relativeTo:)`, damit die dynamische Schriftgröße bleibt. Alles andere bleibt in der Systemschrift.
- Bilder: die drei WebP-Bilder aus der Vorlage als `ios/App/Resources/cover-uebersicht.webp`, `cover-tag.webp` und `cover-nacht.webp`, zusammen etwa 650 KB. XcodeGen legt sie als Ressourcen an. Geladen werden sie über `UIImage(contentsOfFile:)`, mit einem Verlauf zum Grund wie in der Vorlage.

**Bausteine** (`ios/App/Design/`): `Card`, `HeroCard` und `MetricTile` fallen weg. Neu sind:
- `Cover`: Bild, Kopfzeile und Titel
- `HeroStats`: drei Werte mit Trennlinien
- `Block`: Abschnitt mit Haarlinie oben
- `Track`: Balken mit Markierung
- `MetricRow`: Zeile mit kleiner Kurve für Analyse

In neuer Optik wiederverwendet werden `TrendChart`, `SleepTimeline`, `SleepWindowChart`, `ActivationStrip`, `ChartModeToggle`, `NumberField`, `DisplayFormat` und `SampleData`. `TrendChart` bekommt gestrichelte Hilfslinien mit Werten rechts. Dazu kommt Antippen und Ziehen wie in der Vorlage, über `chartXSelection`: angezeigt wird der Wert mit Datum oder „Keine Daten“.

**Navigation** (`RootView.swift`): Die Tab-Leiste liegt flach am unteren Rand: Übersicht (Start), Tag, Nacht, Analyse. Die Kopfzeile jeder Seite zeigt das Datum, den Hinweis auf Beispielwerte und zwei Knöpfe:
- Armband, mit Akku, „Sync …“ oder „Offline“
- Profil

Antippen eines Werts springt wie in der Vorlage zur passenden Seite oder Kennzahl.

**Bildschirme** (`ios/App/Views/`):

| Neu | aus | Daten |
|---|---|---|
| `OverviewView` Übersicht | neu | Puls heute echt (Stundenmittel als kleine Kurve), sonst Beispielwerte |
| `TodayView` Tag | `TodayView` | Puls heute echt mit Diagramm, Tief, Mittel, Hoch, sonst Beispielwerte |
| `SleepView` Nacht | `SleepView` | Beispielwerte, Schlafziel aus dem Profil |
| `TrendsView` Analyse | `TrendsView` | Beispielwerte, eine gewählte Kennzahl groß, darunter „Letzte Werte“ |
| Blatt Armband | `BandView` | echt: Zustand, Akku, letzter Sync, automatischer Sync, Knopf, Suche, letzte Syncs, Verweise |
| Blatt Daten und Export | `DataCard` | echt, siehe Teil C |
| Blatt Diagnose | `DiagnosticsView` | Inhalt unverändert |
| Blatt Profil und Ziele | `SettingsView` | echt, speichert weiter sofort. Reihenfolge: Ziele, Über dich, Berechnet |
| Blätter Erholung, Belastung | neu | Beispielwerte |

- „Armband trennen“ bleibt eine Rückfrage. Die Logik in `AppModel` und `BandCentral` bleibt unverändert, ebenso „jetzt“ oder „um HH:MM“ bei Puls heute.
- **Beispielwerte:** Nacht und Analyse tragen „Beispielwerte“, Übersicht und Tag „Beispielwerte außer Puls“. Jede Seite endet mit „Eigene Näherungen, kein Medizinprodukt.“
- **Statusleiste:** Auf Tag ist der obere Rand hell, dort braucht sie dunkle Schrift. Das lässt sich erst auf dem iPhone prüfen.

**Texte, die gegenüber der Vorlage berichtigt werden** (Gegencheck, Abschnitt in Klammern):
- **Nacht (4.4, 4.6):**
  - „Schlaffenster 7 h 58 min · 23:41 bis 07:39“ statt „im Bett“, „Schlaffenster der letzten sieben Nächte“ statt „Bettzeiten“.
  - Keine Schwelle wie „gut ab 85 %“ oder „bis 30 min sehr regelmäßig“.
- **Belastung (5.3):**
  - Kein „/ 100“ und kein „Index zwischen 0 und 100“, stattdessen „Eigener Index, nur mit dir selbst vergleichbar“.
  - Der Balken reicht bis zum doppelten eigenen Schnitt, die Markierung steht beim Schnitt.
  - In Analyse ohne „von 100“, die Achse folgt den Werten.
- **Aktivierung (7.3, 7.4):**
  - „über deinem üblichen Wert um diese Zeit“ statt „über deinem Ruhewert“.
  - Legende „stark erhöht“ statt „Hoch“.
  - Hinweis „Auch Essen, Alkohol, Training oder ein Infekt heben den Puls in Ruhe.“ statt Hitze.
- **Erholung (6.2, 6.3):** „Das 7-Nächte-Mittel der HRV liegt in deinem Normalbereich, der Ruhepuls ist unauffällig.“ statt „lagen letzte Nacht in deinem Bereich“.
- **Profil (8.2):** „Ruheumsatz (nach Mifflin)“ auf 10 kcal gerundet statt „Grundumsatz pro Tag“. Altersgrenzen und der angenommene Ruhepuls bleiben wie bisher in der App, beides ist offen.

## Teil C: Speicher und letzter Export

- **BandKit `SQLiteStore.swift`:** `databaseBytes()` aus `PRAGMA page_count` × `page_size`, mit Test.
- **BandKit, neue Datei `ExportReminder.swift`:** `isDue(lastExportAt:now:days: 7)`. Fällig ist ein Export, wenn es noch keinen gab, wenn der letzte 7 Tage oder älter ist und wenn sein Datum in der Zukunft liegt. Nach dem Muster von `AutoSync.olderThan`, mit Tests.
- **App `AppModel.swift`:** `ExportDefaults.lastExportAt` in UserDefaults nach dem Muster von `SyncDefaults`, gesetzt nur bei `check.matches(result)`. Neue Eigenschaften `storedBytes` und `lastExportAt`, gelesen in `refreshStoredCount()`.
- **Blatt Daten und Export:**
  - Zeilen: Größe in MB (`DisplayFormat.megabytes`), Pakete, Letzter Export, Speicherort, Format. Ist ein Export fällig, steht der letzte Export rot mit „Export empfohlen“.
  - Darunter Export mit Teilen und Kontrolle sowie „Messprotokoll kopieren“.
  - Ist ein Export fällig, zeigt auch die Zeile „Daten und Export“ im Blatt Armband den roten Hinweis.
- `ios/project.yml`: Version 0.7.0.

## Teil D: Doku

- `docs/oberflaeche.md` neu nach der Vorlage: Grundsätze, Farben, Bausteine, Bildschirme, Beispielwerte, Prüfliste.
- `docs/offene-funde.md`:
  - Streichen: „Oberfläche nennt das Schlaffenster im Bett“, „Balken der Belastung gegen 100“.
  - „Ruheumsatz in den Einstellungen“ bleibt nur für den Namen `basalMetabolicRate` in `Profile.swift`.
  - „Schlafeffizienz gegen den Richtwert der NSF“ bleibt für die echte Auswertung, ohne Verweis auf die Oberfläche.
  - Neu aus der Prüfung vom 20.12.:
    - Ruhepuls als Band, obwohl 6.3 nur Baseline und Schwellen kennt.
    - HRV-Kachel und -Verlauf zeigen Nachtwerte statt des 7-Nächte-Mittels (6.2).
    - 4.5 und 8.5 widersprechen sich beim Richtwert für das Alter.
- `fahrplan.md`, `README.md`: Link auf die Vorlage, Verzeichnisbaum mit `Resources`.
- Memory „Tab Armband“ wird zu „Blatt Armband“. Notiz im Vault zum Umbau.

## Teil E: erstes Release 0.7.0

Jeder Merge und Push nur auf ausdrückliche Anweisung.

1. Je Feature-Branch ein Code-Review. Für die Oberfläche startet Micha den Build und prüft auf dem iPhone. Danach Merge nach `develop`.
2. `release/0.7.0` von `develop`, Security-Check über alles seit Beginn (`/security-review`). Weil das Repo öffentlich ist, werden zusätzlich Doku und Git-Historie auf persönliche Angaben geprüft: Seriennummer, Trage- und Ladezeiten, das Rechenbeispiel im Profil.
3. `CHANGELOG.md` neu: 0.7.0 ausführlich, 0.1.0 bis 0.6.0 knapp.
4. Merge nach `main` (neu) und zurück nach `develop`, Tag `v0.7.0`.

## Commits (klein, Deutsch, Autor luag0d, ohne KI-Hinweis)

Branch 1:
- `Doku: Plan für Etappe 1`: dieser Plan als `docs/etappe-1-grundlage-und-oberflaeche.md`, verlinkt aus `README.md` und `fahrplan.md` (Wunsch von Micha)
- `Web-App: entfernen samt Tests und Pages-Workflow`
- `Doku: Web-App aus CLAUDE.md, README und Doku streichen, AGENTS.md verweist auf CLAUDE.md`
- `Doku: Uhr am 06.12. vermutlich von der WHOOP-App gestellt`

Branch 2:
- `Doku: Vorlage Höhenluft statt Mockup`
- `Speicher: Größe der Datenbank abfragen`
- `Export: Erinnerung nach 7 Tagen ohne Export`
- `Oberfläche: Farben, Schrift und Bilder nach Höhenluft`
- `Oberfläche: Bausteine und Diagramme`
- `Oberfläche: Übersicht, Tag, Nacht und Analyse`
- `Oberfläche: Armband, Daten und Export, Profil als Blätter, Version 0.7.0`
- `Doku: Oberfläche nach Höhenluft, Funde aus dem Gegencheck`

## Prüfung

- `scripts/swift-test.sh` lokal grün, mit neuen Tests für `databaseBytes` und `ExportReminder`.
- `grep` über das Repo:
  - keine Verweise mehr auf `app/`, `npm`, `pages.yml` und IndexedDB, außer in der Geschichte
  - keine Texte mehr wie „im Bett“, „/ 100“, „Grundumsatz“ oder „Hitze“ in `ios/App/`
- `ios/App/` lässt sich lokal nicht kompilieren. Das prüft erst der Build in GitHub Actions, den Micha startet. Auf dem iPhone prüfen:
  - die vier Tabs und die Sprünge
  - Bilder und Statusleiste
  - Diagramme ziehen, 7, 28 und 90 Tage
  - Armband verbinden und synchronisieren
  - Export mit Datum und roter Warnung
  - Diagnose
  - Profil speichert
  - Hintergrund-Sync unverändert
  - Version 0.7.0
  - VoiceOver und große Schrift stichprobenartig
- Micha schaltet danach GitHub Pages ab.
