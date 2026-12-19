# Oberfläche der iOS-App

**Stand:** Version 0.6.0 vom 10.12.2026. Farben, Bausteine und alle Bildschirme sind gebaut. Echt sind der Armband-Bildschirm, die Einstellungen und auf Heute die Karte „Puls heute“. Die übrigen Karten auf Heute sowie Schlaf und Verlauf zeigen Beispielwerte, bis die Auswertung gebaut ist.

**Vorlage:** die Mockups „Fitness Tracker Mockups“ vom 09.12.2026 mit fünf Bildschirmen, https://claude.ai/artifact/Bmer57rxa6mw4GgusKzuGS (privat, nur für den Besitzer zu öffnen).

## Grundsätze

- Fest dunkel, große runde Karten, eine Farbe pro Thema, schwebende Tab-Leiste.
- Pro Bildschirm oben ein farbiger Block mit dem wichtigsten Wert, darunter dunkle Karten.
- Werte immer mit Einheit und Bezug: eigenes Ziel, eigener Normalbereich oder eigener Schnitt. Keine Prozentwerte für Erholung (siehe [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 6.6).
- Jeder Bildschirm mit Messwerten endet mit dem Hinweis „Eigene Näherungen, kein Medizinprodukt.“
- **Beispielwerte sind sichtbar markiert:** Heute, Schlaf und Verlauf tragen oben den Hinweis „Beispielwerte, Auswertung folgt“. Er verschwindet erst, wenn der jeweilige Bildschirm echte Werte zeigt.
- Schrift ist die System-Schrift in der runden Variante, in Textstilen. Dynamische Schriftgröße funktioniert damit.
- Die App ist auf Deutsch festgelegt (`developmentLanguage: de` und `CFBundleLocalizations` in `ios/project.yml`). Ohne diese Angabe nimmt iOS Englisch, und Datum, Zahlen und relative Zeiten erscheinen englisch.
- Bedienelemente sind mindestens 44 Punkte hoch. Diagramme und Streifen haben eine Beschreibung für VoiceOver.

## Farben

Definiert in `ios/App/Design/Theme.swift`.

| Name | Wert | Verwendung |
|---|---|---|
| Hintergrund | `#0d1016` | Bildschirm, Text auf farbigen Blöcken |
| Karte | `#161a22` | Karten und Kacheln |
| Erhöht | `#1f2430` | Spuren, Pillen, Eingabefelder |
| Tab-Leiste | `#1b202a` | Tab-Leiste |
| Trennlinie | `#272d39` | Linien zwischen Zeilen, Rand der Tab-Leiste |
| Text | `#f3f5f8` | Text, aktiver Tab |
| Grau | `#8a93a3` | Beschriftungen, Einheiten, Hinweise |

| Thema (`enum Topic`) | Farbe | Wert |
|---|---|---|
| Erholung, HRV | Mint | `#5fe3b0` |
| Schlaf | Lavendel | `#9d8cff` |
| Belastung, Bewegung | Koralle | `#ff8a5c` |
| Puls, Ruhepuls | Rosé | `#ff5f7e` |
| Atmung, Armband | Himmelblau | `#5cc8ff` |
| Hinweis, Aktivierung | Bernstein | `#ffc65a` |

Ältere Werte in Diagrammen haben die Themenfarbe mit halber Deckkraft, der neueste die volle Farbe. Radien: 26 für Karten und Blöcke, 22 für Kacheln, 14 für Bedienelemente.

## Bausteine

Alle unter `ios/App/Design/`.

| Baustein | Datei | Zweck |
|---|---|---|
| `ScreenHeader` | `Cards.swift` | Titel mit kleiner Zeile darüber, optional Knopf rechts |
| `HeroCard` | `Cards.swift` | farbiger Block mit Hauptwert, Pille und eigenem Inhalt |
| `Card` | `Cards.swift` | dunkle Karte, Grundbehälter |
| `MetricTile` | `Cards.swift` | Kachel im Raster, optional mit Fortschrittsbalken |
| `CardHeader`, `TopicLabel`, `Pill` | `Cards.swift` | Kopfzeile einer Karte: Punkt in Themenfarbe, Titel, Pille |
| `ValueText` | `Cards.swift` | große Zahl mit kleiner Einheit |
| `StepBar` | `Cards.swift` | Fortschritt zum Ziel |
| `SampleNotice` | `Cards.swift` | Hinweis „Beispielwerte, Auswertung folgt“ |
| `FootNote`, `CardNote` | `Cards.swift` | Hinweistext unter dem Bildschirm oder in der Karte |
| `SegmentedControl` | `Controls.swift` | Auswahl in eigener Optik (Zeitraum, Geschlecht) |
| `ChartModeToggle` | `Controls.swift` | Umschalter Balken oder Verlauf |
| `SettingsRow`, `RowValue` | `Controls.swift` | Zeile mit Beschriftung links, Wert oder Schalter rechts |
| `NumberField` | `Controls.swift` | Zahleneingabe in einer Zeile |
| `ThemedToggle`, `CapsuleButtonStyle` | `Controls.swift` | Schalter und runde Knöpfe |
| `TrendChart` | `Charts.swift` | Werte über Stunden oder Tage als Balken oder Linie mit Fläche, optional Normalbereich und gestrichelte Ziellinie (Swift Charts). Mit Normalbereich ist das Band die einzige Fläche |
| `RangeBar` | `Charts.swift` | Wert als Punkt auf dem eigenen Normalbereich |
| `SleepTimeline` | `Charts.swift` | Nacht als Streifen aus Schlaf- und Wachabschnitten |
| `SleepWindowChart` | `Charts.swift` | Einschlaf- und Aufwachzeit mehrerer Nächte |
| `ActivationStrip` | `Charts.swift` | Aktivierung in Ruhe, ein Feld pro halbe Stunde, mit Legende |
| `DisplayFormat` | `DisplayFormat.swift` | Zahlen, Dauern und Uhrzeiten als Text |

**Neue Karte bauen:** `Card` mit `CardHeader(topic:title:pill:)` oben, darunter `ValueText` und bei Verläufen ein `TrendChart` mit eigenem `ChartModeToggle`. Neue Farben kommen nur über `Topic` dazu, nicht als Einzelwert in einer Ansicht.

## Bildschirme

Unter `ios/App/Views/`. `RootView` hält die vier Bereiche und die eigene Tab-Leiste: der aktive Tab ist eine helle Pille mit Symbol und Namen, die anderen zeigen nur das Symbol. Die Einstellungen öffnen als Blatt, erreichbar über das Symbol oben auf Heute und die Zeile „Profil und Ziele“ auf Armband. Die App startet auf Heute. Nach Mitternacht oder beim Öffnen an einem neuen Tag zeichnet sie die Bildschirme neu, damit Datum und Tagesdiagramme stimmen.

| Bildschirm | Datei | Daten |
|---|---|---|
| Heute | `TodayView.swift` | „Puls heute“ echt, aus `AppModel`. Sonst Beispielwerte. Schlaf- und Bewegungsziel aus dem Profil |
| Schlaf | `SleepView.swift` | Beispielwerte. Schlafziel aus dem Profil |
| Verlauf | `TrendsView.swift` | Beispielwerte für 7, 28 und 90 Tage. Schlafziel aus dem Profil |
| Armband | `BandView.swift` | echt, aus `AppModel` |
| Diagnose | `DiagnosticsView.swift` | echt, Unterseite von Armband |
| Einstellungen | `SettingsView.swift` | echt, aus `ProfileStore` |

**Heute:** Erholung in drei Stufen (unter Normal, Normal, über Normal), Kacheln Schlaf und Belastung, Puls heute, Bewegung der Woche gegen das Ziel, Kacheln HRV und Ruhepuls mit Normalbereich, Aktivierung in Ruhe. Die Kachel Schlaf führt zum Schlaf-Bildschirm.

**Puls heute** zeigt den letzten Minutenwert („jetzt“ oder „um HH:MM“), das Mittel je Stunde von 0 Uhr bis jetzt und Tief, Mittel und Hoch des Tages. Gibt es heute noch keinen Minutenwert, steht dort „Noch keine Pulswerte heute“. Die Rechnung steht in [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 3.5. Gibt es noch keinen Minutenwert, aber die App arbeitet gerade gespeicherte Daten durch, steht dort „Pulswerte werden berechnet“. Alle anderen Karten auf Heute tragen eine gelbe Pille „Beispiel“, der Hinweis oben lautet „Beispielwerte außer Puls heute, Auswertung folgt“. Die Pille ersetzt vorübergehend „7 Nächte“ bei der Erholung, „Ziel … min“ bei der Bewegung und „vorläufig“ bei der Aktivierung. Diese Pillen kommen mit der echten Auswertung der jeweiligen Karte zurück.

**Schlaf:** Dauer mit Bettzeit, Verlauf der Nacht, Effizienz, Wachzeit und Aufwachen, Werte der Nacht (Ruhepuls, HRV, Atmung), Regelmäßigkeit über sieben Nächte. Knöpfe für die vorige und nächste Nacht aus dem Mockup kommen erst mit echten Nächten.

**Verlauf:** Zeitraum 7, 28 oder 90 Tage. Tage ohne Wert bleiben im Liniendiagramm eine Lücke, die Linie wird nicht darüber gezogen. Karten für HRV mit Normalbereich, Ruhepuls, Schlafdauer mit Ziellinie, Belastung und Atmung im Schlaf. Jede Karte schaltet einzeln zwischen Balken und Verlauf um.

**Armband:**

- Farbblock mit dem Zustand der Verbindung, Akku und letztem Sync. Darin der eine passende Knopf: verbinden, suchen, Suche beenden, abbrechen oder „Jetzt synchronisieren“. „Jetzt synchronisieren“ startet den Voll-Download ohne Rückfrage, so wie es der automatische Sync auch tut.
- Während der Suche eine Liste der gefundenen Armbänder.
- Schalter für den automatischen Sync und die letzten fünf Syncs mit Uhrzeit, Anlass, Datensätzen und Dauer. Abgebrochene Syncs stehen in Koralle.
- Daten: Zahl der gespeicherten Pakete, Export mit Teilen-Knopf und Kontrolle, Messprotokoll kopieren.
- Zeilen „Profil und Ziele“, „Diagnose“ und „Armband trennen“ (mit Rückfrage, schaltet den automatischen Sync aus).

**Diagnose:** die technischen Abschnitte des bisherigen einzigen Bildschirms: Verbindung, Probe, Voll-Download mit Rückfrage, Details des letzten Downloads, gespeicherte Pakete, Messprotokoll mit Protokollzeilen, Version, Build und Commit.

**Einstellungen:**

- Über dich: Geschlecht (weiblich, männlich, keine Angabe), Geburtsjahr, Größe, Gewicht.
- Daraus berechnet: Maximalpuls, Grenze der moderaten Bewegung, Grundumsatz. Fehlt eine Angabe, steht dort „–“ und ein Hinweis, welche Angabe fehlt.
- Ziele: Schlafziel, Bewegung pro Woche, eigener Maximalpuls.
- Jede Änderung wird sofort gespeichert. Formeln und Grenzen stehen in [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 8.5.

## Abgeleitete Daten

Die Auswertung rechnet nicht bei jedem Öffnen alle Originalpakete neu durch. `AppModel.refreshEvaluation()` liest nur die neu dazugekommenen Pakete, legt den Puls je Sekunde in der Tabelle `heart_seconds` ab und rechnet dann den heutigen Tag aus. Das läuft nach jedem fertigen Download im Vordergrund, beim Öffnen der App und nach Mitternacht.

- **Speicherformat:** Schema 2 der Datenbank, neue Tabellen `heart_seconds` (Sekunde, Puls) und `derive_state` (bis zu welchem Paket schon abgeleitet ist). Eine Datenbank mit Schema 1 bekommt die Tabellen beim ersten Öffnen, die Originalpakete bleiben unverändert.
- **Ablauf:** in Stücken zu 2.000 Paketen, jedes Stück in einer eigenen Transaktion. Ein laufender Sync wartet so höchstens auf ein Stück. Wird die App mittendrin beendet, macht der nächste Lauf am gesicherten Punkt weiter.
- **Erster Start nach dem Update:** arbeitet alle bisher gespeicherten Pakete nach, die ältesten zuerst. Das kann bei vielen Tagen ein paar Minuten dauern. Bis dahin steht auf der Karte „Pulswerte werden berechnet“, der heutige Tag erscheint erst danach.
- **Formatversion:** Abgeleitet werden nur Datensätze der Version 24, bei der Zeit und Puls am eigenen Armband bestätigt sind. Andere Versionen bleiben in den Originalpaketen, die App schreibt ihre Zahl ins Messprotokoll.
- **Neu berechnen:** Abgeleitete Tabellen lassen sich jederzeit leeren (`resetDerived()`) und aus den Originalpaketen neu aufbauen, etwa wenn sich eine Rechnung ändert. In der App gibt es dafür noch keinen Knopf.
- **Größe:** etwa 1 MB pro Tag, gegenüber rund 9 MB Originalpaketen.

## Beispielwerte

`ios/App/Sample/SampleData.swift` liefert feste Zahlen und Reihen. Die Reihen entstehen aus Wellen und einem festen Muster, damit die Diagramme bei jedem Start gleich aussehen. Nichts davon ist gemessen. Sobald eine Auswertung gebaut ist, liest der Bildschirm sie statt der Beispielwerte, und der Hinweis fällt weg. Ist keine Karte mehr auf Beispielwerte angewiesen, wird die Datei gelöscht.

## Profil

`ios/App/Model/ProfileStore.swift` lädt und speichert das Profil als `profil.json` im Ordner „Daten“ neben der Datenbank: nur auf diesem iPhone, von Backups ausgenommen, gleiche Dateischutz-Klasse. Größe, Gewicht und Geburtsjahr sind Gesundheitsdaten und gehören deshalb nicht in `UserDefaults`. Die Datei ist erst nach dem ersten Entsperren lesbar. Startet iOS die App vorher im Hintergrund, bleibt das Profil im Speicher leer, wird nie über die Datei geschrieben und beim nächsten Öffnen der App neu gelesen. Lässt sich die Datei gar nicht lesen, zeigen die Einstellungen einen Hinweis und speichern keine Änderungen. Das Profil selbst (`Profile`) und die Formeln (`ProfileEstimates`) liegen in BandKit und sind unter Linux getestet.

## Prüfung auf dem iPhone

Den Code in `ios/App/` kann lokal niemand kompilieren, er wird erst im Build in GitHub Actions geprüft. Nach dem Build:

1. Vier Tabs wechseln, Einstellungen über Heute und über Armband öffnen und mit „Fertig“ schließen.
2. Umschalter Balken und Verlauf auf Heute und Verlauf, Zeitraum 7, 28 und 90 Tage.
3. Profil eintragen, App beenden und neu öffnen: Angaben sind noch da, berechnete Werte stimmen (Rechenbeispiel: männlich, 34 Jahre, 178 cm, 76 kg ergibt Maximalpuls 184, moderate Bewegung ab 110, Grundumsatz 1.708 kcal).
4. Schlafziel und Bewegungsziel ändern: Heute, Schlaf und Verlauf zeigen das neue Ziel.
5. Armband: verbindet sich von selbst, „Jetzt synchronisieren“, Liste der Syncs, Export teilen, Messprotokoll kopieren.
6. Diagnose: Probe, Version zeigt 0.6.0.
7. Hintergrund-Sync läuft wie in 0.4.1 weiter.
8. Puls heute: Nach dem ersten Öffnen steht „Pulswerte werden berechnet“, bis die alten Daten nachgearbeitet sind, danach der Verlauf bis zur aktuellen Stunde. Tief, Mittel und Hoch sind plausibel. Nach einem Sync wird das Diagramm länger, und „jetzt“ steht beim Wert, solange der letzte Minutenwert höchstens 15 Minuten alt ist.
9. Ein Sync während des Nacharbeitens läuft ohne Abbruch durch.
10. Uhrzeit des Armbands: Im Messprotokoll antwortet SET_CLOCK im Handshake, und beim nächsten Verbinden zeigt die HELLO-Antwort eine gültige Uhr. Danach kommen wieder Datensätze ([protokoll.md](protokoll.md#uhrzeit-des-armbands)).

## Offen

- Echte Auswertungen für HRV, Ruhepuls, Schlaf und Belastung. Sie ersetzen die Beispielwerte Karte für Karte. Vorher klärt der Feld-Check ([feldcheck.md](feldcheck.md)), welche Felder der Datensätze tragen.
- Kalorien. Das Profil ist dafür vorbereitet, gezeigt wird nur der Grundumsatz in den Einstellungen.
- Der Armband-Bildschirm zeigt die Zahl der gespeicherten Pakete, nicht die Größe in MB wie im Mockup. Dafür fehlt noch eine Abfrage im Speicher.
