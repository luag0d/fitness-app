# Plan: SwiftUI-Gerüst der Oberfläche (Version 0.5.0)

**Stand:** Am 09.12.2026 geplant. Schritt 4 ist seit dem 10.12.2026 abgeschlossen ([schritt-4-sync-hintergrund.md](schritt-4-sync-hintergrund.md)), der Plan kann umgesetzt werden. Noch nichts davon ist gebaut.

**Vorlage:** die Mockups „Fitness Tracker Mockups“ mit fünf Bildschirmen (Heute, Schlaf, Verlauf, Armband, Einstellungen): https://claude.ai/artifact/Bmer57rxa6mw4GgusKzuGS (privat, nur für den Besitzer zu öffnen).

## Kontext

Die App hat bisher einen einzigen technischen Bildschirm (`ios/App/Views/ContentView.swift`, eine Standard-Liste) für Verbindung, Sync, Export und Messprotokoll. Die Mockups legen die künftige Oberfläche fest: dunkel, große runde Karten, eine Farbe pro Thema, schwebende Tab-Leiste.

Das Gerüst baut die Oberfläche **als wiederverwendbare Vorlage**: Farben, Bausteine und alle Bildschirme stehen, die Auswertung kommt später. Heute, Schlaf und Verlauf zeigen deshalb **Beispielwerte**. Echt sind von Anfang an: der Armband-Bildschirm (bestehender Sync, neu gestaltet) und die Einstellungen mit Profil.

Die Sync-Logik (`AppModel`, `BandCentral`, Sync in `BandKit`) wird **nicht verändert**. Der Hintergrund-Sync läuft mit dem neuen Build wie in 0.4.0 weiter.

## Getroffene Entscheidungen

- **Eigener Branch `feature/ios-layout`**, abgezweigt von `feature/ios-app` (nicht von `develop`, weil die iOS-App dort noch nicht liegt). So bleibt 0.4.0 für den Test von Schritt 4 unberührt baubar.
- **Beispielwerte sind sichtbar markiert:** Auf Heute, Schlaf und Verlauf steht oben ein Hinweis „Beispielwerte, Auswertung folgt“. Sonst sähen erfundene Zahlen in der echten App wie Messwerte aus.
- **Diagramme mit Swift Charts** (`import Charts`). Das ist ein Apple-Framework ab iOS 16, keine Abhängigkeit. Balken und Linie sind dort dieselben Daten mit anderem Zeichen, der Umschalter wird damit einfach.
- **Geburtsjahr statt Alter** im Profil. Das Alter wird daraus berechnet und angezeigt.
- **Profil liegt als Datei im Ordner „Daten“** neben der Datenbank (von Backups ausgenommen, gleiche Dateischutz-Klasse), nicht in `UserDefaults`. Größe und Gewicht sollen nicht im iCloud-Backup landen.
- **„Jetzt synchronisieren“ ohne Rückfrage.** Der automatische Sync macht denselben Voll-Download ohnehin ohne Dialog. Die Rückfrage bleibt beim Voll-Download in der Diagnose.
- **`docs/layout-vorschlag.html` wird gelöscht** (nie committet, inzwischen überholt). Die Doku beschreibt das Design stattdessen in `docs/oberflaeche.md`.

## Ansatz

### 1. BandKit: Profil und abgeleitete Werte (testbar unter Linux)

Neue Datei `ios/Packages/BandKit/Sources/BandKit/Profile.swift`:

- `enum Sex { female, male, unspecified }`
- `struct Profile: Codable, Equatable, Sendable`: `sex`, `birthYear`, `heightCm`, `weightKg` (alle optional), `sleepGoalHours` (8), `weeklyActivityGoalMinutes` (150), `maxHeartRateOverride` (optional). Dazu `age(inYear:)` und ein Begrenzen auf sinnvolle Bereiche.
- `enum ProfileEstimates`, reine Funktionen nach [berechnungsgrundlagen.md](berechnungsgrundlagen.md):
  - `maxHeartRate(age:)` = 208 − 0,7 × Alter (Tanaka, Abschnitt 5.1); `effectiveMaxHeartRate(profile:year:)` nimmt den eigenen Wert, wenn gesetzt.
  - `reserveThreshold(fraction:resting:max:)` für die Grenze „moderat ab 40 %“ (5.1, 5.2).
  - `basalMetabolicRate(profile:year:)` nach Mifflin (8.2).
  - `trimpWeight(fraction:sex:)` mit den Konstanten nach Banister (5.3).
  - Bei „keine Angabe“: Mittel aus dem Ergebnis für Frauen und Männer (eigene Festlegung, wird dokumentiert).
- Tests in `Tests/BandKitTests/ProfileTests.swift` (Swift Testing): bekannte Rechenbeispiele, fehlende Angaben ergeben `nil`, Grenzen, Kodieren und Dekodieren.

Erholung, HRV und Schlaf nutzen das Profil nicht (Vergleich nur mit den eigenen Werten, Abschnitt 3.4).

| Angabe | Geht ein in | Formel |
|---|---|---|
| Alter | Maximalpuls, damit Pulszonen, Bewegungsminuten und Belastung | Tanaka: 208 − 0,7 × Alter |
| Geschlecht | Gewichtung der Belastung, Grundumsatz | Banister TRIMP, Mifflin |
| Größe, Gewicht | Grundumsatz und später Kalorienverbrauch | Mifflin, Keytel |

### 2. App: Design-Grundlage (`ios/App/Design/`)

- `Theme.swift`: Farben aus dem Mockup (Hintergrund `#0d1016`, Karte `#161a22`, Themenfarben Mint `#5fe3b0`, Lavendel `#9d8cff`, Koralle `#ff8a5c`, Rosé `#ff5f7e`, Himmelblau `#5cc8ff`, Bernstein `#ffc65a`), Radien (26, 22, 14), Abstände, Schrift `.system(design: .rounded)`. `enum Topic` ordnet jedem Thema seine Farbe zu (Erholung Mint, Schlaf Lavendel, Belastung Koralle, Puls Rosé, Atmung und Armband Himmelblau, Hinweis Bernstein). Die App ist fest dunkel (`.preferredColorScheme(.dark)`).
- `Cards.swift`: `Card`, `HeroCard` (kompakter Farbblock), `MetricTile`, `TopicLabel` (Punkt + Titel), `Pill`, `SampleNotice`.
- `Controls.swift`: `SegmentedControl` (eigene Optik), `ChartModeToggle` (Balken/Verlauf), `SettingsRow`, `NumberField`, Schalter- und Knopf-Stile.
- `Charts.swift`: `TrendChart` (Swift Charts, Balken oder Linie mit Fläche, optional Normalbereich und Ziellinie), `StepBar` (drei Stufen), `RangeBar`, `SleepTimeline`, `ActivationStrip`.

### 3. App: Bildschirme (`ios/App/Views/`)

- `RootView.swift`: vier Bereiche mit **eigener schwebender Tab-Leiste** (aktiver Tab als helle Pille), keine Standard-Tab-Leiste. Einstellungen öffnen als Blatt mit „Fertig“, erreichbar über das Symbol auf Heute und die Zeile auf Armband.
- `TodayView.swift`: kompakter Erholungs-Block in drei Stufen, Kacheln Schlaf und Belastung, Puls heute, Bewegung der Woche, Kacheln HRV und Ruhepuls mit Bereichsbalken, Aktivierung in Ruhe. Keine Sync-Info.
- `SleepView.swift`: kompakter Block mit Dauer und Bettzeit, Verlauf der Nacht, Effizienz/Wachzeit/Aufwachen, Werte der Nacht, Regelmäßigkeit.
- `TrendsView.swift`: Zeitraum 7/28/90 Tage, Karten für HRV, Ruhepuls, Schlafdauer, Belastung, Atmung, jede mit Umschalter Balken/Verlauf.
- Diese drei lesen ihre Werte aus `ios/App/Sample/SampleData.swift` (feste Beispielwerte, Reihen für 7, 28 und 90 Tage). Schlafziel und Bewegungsziel kommen schon aus dem echten Profil.
- `BandView.swift`: echte Daten aus `AppModel`, nichts Neues im Modell:
  - Farbblock: `statusText`, Akku aus `report?.connection.batteryPercent`, Hauptknopf je nach `phase` (verbinden, suchen, abbrechen, jetzt synchronisieren).
  - Suche: Liste aus `discovered`, `connect(to:)`, `stopScan()`.
  - Automatischer Sync: `autoSync`, `setAutoSync(_:)`; letzte Syncs aus `recentSyncs` (Inhalt der bisherigen `SyncRow`).
  - Daten: `storedNotifications`, Export über `export`, `createExport()` und `ShareLink` wie bisher.
  - Zeilen: „Profil und Ziele“, „Diagnose“, „Armband trennen“ (`disconnect()`).
- `DiagnosticsView.swift`: die technischen Abschnitte aus `ContentView` fast unverändert als Unterseite: Probe, Voll-Download mit Rückfrage, Download-Details, Messprotokoll kopieren, Protokollzeilen, Version/Build/Commit.
- `SettingsView.swift`: Geschlecht, Geburtsjahr, Größe, Gewicht; „Daraus berechnet“ (Maximalpuls, moderate Bewegung ab, Grundumsatz, live aus `ProfileEstimates`); Ziele (Schlafziel, Bewegung pro Woche, eigener Maximalpuls).
- `ContentView.swift` entfällt. `DisplayFormat` zieht in eine eigene Datei um.

### 4. App: Modell und Projekt

- `ios/App/Model/ProfileStore.swift`: `@Observable`, lädt und speichert `Profile` als `profil.json`. `StoreLocation` in `AppModel.swift` bekommt dafür eine kleine Funktion `directory()`, die `databasePath()` mitbenutzt. Sonst bleibt `AppModel` unverändert.
- `ios/App/AppMain.swift`: `RootView` statt `ContentView`, `ProfileStore` anlegen.
- `ios/project.yml`: `MARKETING_VERSION: "0.5.0"`. Neue Dateien unter `App/` nimmt XcodeGen von selbst auf.

### 5. Doku in derselben Iteration

- Neu `docs/oberflaeche.md`: Farben, Bausteine, Bildschirme, was echt ist und was Beispielwert, wie ein Baustein wiederverwendet wird.
- `docs/berechnungsgrundlagen.md`: kurzer Abschnitt „Profilangaben“ (welche Angabe in welche Formel geht, Regel bei „keine Angabe“, eigener Maximalpuls).
- `README.md`: Stand, Ordnerübersicht, Verweis.
- Diese Datei wird gelöscht, sobald das Gerüst gebaut und in `docs/oberflaeche.md` beschrieben ist.

## Commits (klein, auf Deutsch)

1. `Auswertung: Profil mit Maximalpuls, Pulsreserve und Grundumsatz samt Tests`
2. `App: Farben, Schrift und Bausteine der Oberfläche`
3. `App: Diagramme mit Umschalter zwischen Balken und Verlauf`
4. `App: Tab-Leiste und Bildschirme Heute, Schlaf, Verlauf mit Beispielwerten`
5. `App: Armband-Bildschirm neu gestaltet, Diagnose als Unterseite`
6. `App: Einstellungen mit Profil und Zielen, Version 0.5.0`
7. `Doku: Oberfläche beschreiben, Profilangaben in den Berechnungsgrundlagen`

Push und Build nur auf ausdrückliche Anweisung.

## Prüfung

- `scripts/swift-test.sh` lokal grün (deckt BandKit mit dem neuen Profil ab).
- **Der Code in `ios/App/` lässt sich lokal nicht kompilieren.** Das betrifft hier fast alles: rund ein Dutzend neue SwiftUI-Dateien. Geprüft wird er durch Gegenlesen und ein Code-Review über den Diff. Der erste Build in GitHub Actions kann trotzdem Fehler zeigen, die dann anhand des Logs behoben werden.
- Test auf dem iPhone nach dem Build:
  1. Vier Tabs wechseln, Einstellungen öffnen und schließen.
  2. Umschalter Balken/Verlauf auf Heute und Verlauf, Zeitraum 7/28/90 Tage.
  3. Profil eintragen, App beenden und neu öffnen: Angaben sind noch da, berechnete Werte stimmen.
  4. Armband: verbindet sich von selbst, „Jetzt synchronisieren“, Liste der Syncs, Export teilen.
  5. Diagnose: Probe, Messprotokoll kopieren, Version zeigt 0.5.0.
  6. Hintergrund-Sync läuft wie in 0.4.0 weiter.

## Nicht in diesem Schritt

- Echte Auswertungen (Puls, HRV, Schlaf, Belastung) und der Feld-Check der Rohdaten.
- Kalorien-Anzeige. Das Profil ist dafür vorbereitet, gezeigt wird nur der Grundumsatz in den Einstellungen.
- Zusammenführen nach `develop` (vorher Code-Review und ausdrücklicher Auftrag).
