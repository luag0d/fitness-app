# Oberfläche der iOS-App

**Stand:** Version 0.7.0 vom 20.12.2026. Die Oberfläche folgt der Vorlage „Höhenluft“. Echt sind „Puls heute“ auf Übersicht und Tag, das Blatt Armband mit seinen Unterseiten „Daten und Export“ und „Diagnose“ sowie das Blatt „Profil und Ziele“. Alles andere zeigt Beispielwerte, bis die Auswertung gebaut ist.

**Vorlage:** [hoehenluft.html](hoehenluft.html) mit Beispielwerten, im Browser zu öffnen. Einige Texte der Vorlage sind in der App nach dem Gegencheck der Berechnungsgrundlagen berichtigt. Welche, steht in [etappe-1-grundlage-und-oberflaeche.md](etappe-1-grundlage-und-oberflaeche.md), Teil B.

## Grundsätze

- **Tinte und Papier:** dunkler Grund in Tinte, Text in Papier. Jede Seite hat einen Akzent: Glut für Übersicht, Tag und Analyse, Himmel für Nacht.
- **Schrift:** Titel und große Werte in Iowan Old Style (`IowanOldStyle-Roman`, Teil von iOS) über `Font.serif(_:relativeTo:)`. Alles andere ist die Systemschrift in Textstilen. Beide wachsen mit der dynamischen Schriftgröße.
- **Titelbilder:** Übersicht, Tag und Nacht beginnen mit einem Landschaftsbild, darin Kopfzeile und Titel. Das Bild geht oben in die Farbe hinter der Statusleiste und unten in den Grund der Seite über. Analyse hat kein Titelbild.
- **Flache Abschnitte:** keine Karten. Abschnitte sind durch eine Haarlinie oben getrennt, Listen durch Haarlinien zwischen den Zeilen.
- **Flache Tab-Leiste:** am unteren Rand im Grund der Seite, mit Haarlinie oben. Jeder Tab zeigt Symbol und Namen, der aktive steht im Akzent der Seite.
- **Dunkle Blätter:** Armband, Profil, Erholung und Belastung öffnen als dunkle Blätter mit sichtbarem Griff und Schließen-Knopf. Die Vorlage zeigt sie hell; dunkel sind sie auf Wunsch von Micha (20.12.2026).
- **Werte mit Bezug:** Werte stehen mit Einheit und Bezug: eigenes Ziel, eigener Normalbereich oder eigener Schnitt. Keine Prozentwerte für Erholung (siehe [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 6.6). Die Belastung hat keine Obergrenze, sie ist ein eigener Index.
- **Fußzeile:** Jede Seite endet mit „Eigene Näherungen, kein Medizinprodukt.“ Das Blatt Armband endet mit „Kein Server, keine Cloud. Alles bleibt auf dem Gerät.“, das Profil mit „Deine Angaben bleiben auf diesem iPhone.“
- **Beispielwerte sind markiert:** Die Kopfzeile trägt auf Übersicht und Tag „Beispielwerte außer Puls“, auf Nacht und Analyse „Beispielwerte“, jeweils mit einem Punkt davor. Die Blätter Erholung und Belastung tragen den Hinweis „Beispielwerte“ unter dem Titel. Der Hinweis ändert sich oder verschwindet, sobald die Seite echte Werte zeigt.
- **Sprache:** Die App ist auf Deutsch festgelegt (`developmentLanguage: de` und `CFBundleLocalizations` in `ios/project.yml`). Ohne diese Angabe nimmt iOS Englisch, und Datum, Zahlen und relative Zeiten erscheinen englisch.
- **Bedienung:** Bedienelemente sind mindestens 44 pt groß, Listenzeilen mindestens 56 pt hoch. Diagramme und Streifen haben eine Beschreibung für VoiceOver. In einem `TrendChart` geht VoiceOver mit Wischen nach oben und unten durch die Werte. Die Tab-Leiste wächst höchstens bis zur Schriftstufe `xxLarge`.

## Farben

Definiert in `ios/App/Design/Theme.swift`. Jede Farbe ist fest, nichts hängt am hellen oder dunklen Modus des Systems.

| Name (`Theme`) | Wert | Verwendung |
|---|---|---|
| Tinte (`ink`) | `#0c1c26` | Grund von Übersicht, Tag und Analyse, Text auf dem hellen Titelbild von Tag |
| Papier (`paper`) | `#f8f2e8` | Text auf dunklem Grund |
| Glut (`ember`) | `#ff6b45` | Akzent der Tagesseiten |
| Himmel (`sky`) | `#a1c9ff` | Akzent von Nacht |
| Grau (`muted`) | `#a9bac5` | Beschriftungen, Einheiten, Hinweise auf dunklem Grund |
| Linie (`rule`) | Weiß mit 14 % | Haarlinien auf dunklem Grund |
| Bernstein (`amber`) | `#f6cb84` | Hinweise, wach in der Nacht, erhöhte Aktivierung |
| Schiefer (`slate`) | `#56707f` | Bewegung im Streifen der Aktivierung |
| Blau (`blue`) | `#8e91cd` | nach dem Training im Streifen der Aktivierung |
| Gold (`gold`) | `#ffb674` | Symbole und Balken in der Zusammenfassung auf Übersicht |
| Beschriftung (`caption`) | `#c3d1d8` | Beschriftungen in der Zusammenfassung und über den Werten unter dem Titelbild |
| Nachtgrund (`nightGround`) | `#081621` | Grund von Nacht |
| Blatt (`sheetGround`) | `#142833` | Grund der Blätter, etwas heller als Tinte, damit sich das Blatt von der abgedunkelten Seite dahinter abhebt |
| Beispielpunkt (`sampleMark`, `sampleMarkOverview`) | `#e3491c`, auf Übersicht `#ff9862` | Punkt vor dem Hinweis auf Beispielwerte |
| Trennlinie der Kopfzeile (`headerDivider`) | `#718491` mit 27 % | Linie zwischen den Knöpfen Armband und Profil |
| Schalter an (`switchOn`) | `#1d6e5f` | eingeschalteter Schalter |

Der Seitenrand ist 23 pt (`Theme.gutter`).

**Paletten:** Jede Seite und jedes Blatt hat eine `Palette` mit Grund, Text, Grau, Linie, Akzent, Listenakzent und Beispielpunkt. Die Bausteine lesen sie aus der Umgebung (`@Environment(\.palette)`). `RootView` setzt die Palette der Seite, `sheetStyle()` die der Blätter.

| Palette | Grund | Text | Akzent | Beispielpunkt |
|---|---|---|---|---|
| `overview` | Tinte | Papier | Glut | `#ff9862` |
| `day` | Tinte | Papier | Glut | `#e3491c` |
| `night` | Nachtgrund | Papier | Himmel | `#e3491c` |
| `analysis` | wie `day` | | | |
| `sheet` | `#142833` | Papier | Glut, in Listen Himmel | `#e3491c` |

**Titelbilder** (`CoverArt`): `cover-uebersicht.webp`, `cover-tag.webp` und `cover-nacht.webp` in `ios/App/Resources/`. Jedes Bild hat eine Farbe für den oberen Rand (`#071b25`, `#f7efe3`, `#091521`) und geht unten in den Grund der Seite über. Die Höhe ist 65 % der Breite auf Übersicht und 76 % auf Tag und Nacht. Auf dem hellen Bild von Tag steht der Text in Tinte, sonst in Papier.

| Thema (`enum Topic`) | Farbe | Symbol |
|---|---|---|
| Erholung (`recovery`) | Himmel | `leaf` |
| HRV (`hrv`) | Himmel | `waveform.path.ecg` |
| Schlaf (`sleep`) | Himmel | `moon.fill` |
| Atmung (`breathing`) | Himmel | `wind` |
| Belastung (`strain`) | Glut | `bolt.fill` |
| Bewegung (`movement`) | Glut | `figure.walk` |
| Puls und Ruhepuls (`pulse`) | Glut | `heart.fill` |

`Topic` ist die einzige Quelle für Themenfarben. Ältere Werte in Diagrammen haben die Themenfarbe mit 54 % Deckkraft (`Topic.muted`), der neueste die volle Farbe.

## App-Icon

`ios/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png`, 1024 × 1024 Pixel, PNG ohne Transparenz in sRGB. Eine Pulslinie als Bergkamm in Papier, dahinter ein Hang in Graublau und eine Sonne in Glut, auf dem Grund in Tinte. Vorlage von Micha (20.12.2026). Die kleineren Größen und die abgerundeten Ecken erzeugt iOS, in `ios/project.yml` steht dafür `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`. Eigene Fassungen für den dunklen und den getönten Home-Bildschirm gibt es nicht. Wie iOS das Icon dort zeigt, ist noch auf dem iPhone zu prüfen.

## Bausteine

Alle unter `ios/App/Design/`.

| Baustein | Datei | Zweck |
|---|---|---|
| `Theme`, `Palette`, `Topic`, `CoverArt` | `Theme.swift` | Farben, Paletten, Themen und Titelbilder, dazu die Schriften als `Font`-Erweiterung |
| `PageScroll` | `Page.swift` | scrollende Seite oder Blatt mit Seitenrand, Grund und Textfarbe der Palette |
| `Cover` | `Page.swift` | Titelbild mit Verläufen, darin Kopfzeile und Titel. Die Höhe folgt der Breite |
| `CoverLead` | `Page.swift` | kleine Zeile in Großbuchstaben mit Pfeil, darunter der Titel. Mit Aktion ist alles ein Knopf |
| `PageHeader` | `Page.swift` | Kopfzeile: Datum, Hinweis auf Beispielwerte, Knöpfe Armband und Profil |
| `PageFooter` | `Page.swift` | letzte Zeile, sonst „Eigene Näherungen, kein Medizinprodukt.“ |
| `SheetHeader` | `Page.swift` | Titel eines Blatts in Serifenschrift mit Schließen-Knopf, 30 Punkte unter der Oberkante, damit er Abstand zum Griff hat. Auf einer Unterseite im Blatt nur der Titel, 14 Punkte unter der Leiste, zurück geht es über die Leiste |
| `sheetStyle()` | `Page.swift` | dunkles Blatt: Palette `sheet`, dunkles Farbschema, eigener Grund, sichtbarer Griff |
| `Block` | `Blocks.swift` | Abschnitt mit Haarlinie oben, ohne Karte. Mit Aktion ist der ganze Abschnitt ein Knopf |
| `Hairline` | `Blocks.swift` | Linie von 1 pt in der Linienfarbe der Palette |
| `ValueText` | `Blocks.swift` | Zahl mit kleiner Einheit auf derselben Grundlinie |
| `Note`, `SectionTitle` | `Blocks.swift` | Erklärung unter Wert oder Diagramm, kleine Überschrift in Großbuchstaben über einer Liste |
| `TopicTag` | `Blocks.swift` | Symbol in Themenfarbe und Titel, die Überschrift eines Abschnitts |
| `HeroStats`, `HeroStat` | `Blocks.swift` | drei Werte nebeneinander mit Trennlinien unter dem Titelbild, jeder optional mit Sprung |
| `Track` | `Blocks.swift` | Balken zum Wert, optional mit Markierung, etwa beim eigenen Schnitt. VoiceOver liest den Anteil in Prozent oder einen eigenen Text, bei der Belastung Wert und Schnitt |
| `MetricRow`, `Sparkline` | `Blocks.swift` | Zeile einer Kennzahl auf Analyse mit kleiner Kurve, die Kurve ohne Achsen |
| `PressableButtonStyle` | `Controls.swift` | Knopf ohne eigene Optik (`.pressable`), dimmt beim Drücken |
| `PrimaryButtonStyle` | `Controls.swift` | breiter Knopf, mit `prominent: false` die leise Variante |
| `ListRow`, `LinkRow`, `SwitchRow` | `Controls.swift` | Zeile mit Wert, Zeile mit Pfeil, die etwas öffnet, Zeile mit Schalter |
| `ChartModeToggle` | `Controls.swift` | Umschalter Linie oder Balken, zwei Knöpfe zu 44 pt |
| `SegmentedTabs` | `Controls.swift` | Reiter mit Unterstrich, für den Zeitraum auf Analyse |
| `SegmentedControl` | `Controls.swift` | Segmente in einem Rahmen, für das Geschlecht im Profil |
| `NumberField` | `Controls.swift` | Zahleneingabe in einer Zeile. Jeder gültige Wert gilt schon beim Tippen |
| `TrendChart` | `Charts.swift` | Werte über Stunden oder Tage als Linie, optional mit Fläche, oder als Balken (Swift Charts). Gestrichelte Hilfslinien mit Werten rechts, Lücken bleiben Lücken. Optional Normalbereich als Band und Ziel als gestrichelte Linie, dazu je Wert eine Spanne von tief bis hoch als schmaler, blasser Balken hinter Linie oder Balken. Antippen oder Ziehen zeigt Datum und Wert, mit Spanne etwa „14:00 · 89 /min · 70–128“, oder „Keine Daten“ (`chartXSelection`). Tage tragen die Beschriftung in der Tagesmitte, bei 28 und 90 Tagen rücken die äußeren nach innen, Stunden zur vollen Stunde (00:00, 06:00, 12:00, 18:00). Eine feste Skala wie 40 bis 140 beim Puls wächst in Fünfteln mit, wenn ein Wert oder eine Spanne darüber oder darunter liegt |
| `RangeBar` | `Charts.swift` | Wert als Knopf auf dem eigenen Normalbereich |
| `SleepTimeline` | `Charts.swift` | Nacht als Streifen: Schlaf unten in Himmel, wach oben in Bernstein |
| `SleepWindowChart` | `Charts.swift` | Schlaffenster mehrerer Nächte von 22 bis 10 Uhr, die letzte Nacht in voller Farbe |
| `ActivationStrip` | `Charts.swift` | Aktivierung in Ruhe, ein Feld pro halbe Stunde, mit Legende |
| `Legend`, `AxisLabels` | `Charts.swift` | Legende mit farbigen Punkten, Beschriftungen unter einem Streifen |
| `DisplayFormat` | `DisplayFormat.swift` | Zahlen, Dauern, Größen, Datum und Uhrzeit als Text. Uhrzeiten immer mit zwei Stellen, etwa 07:39 |

**Neuen Abschnitt bauen:** `Block` mit `TopicTag(topic:text:)` in der ersten Zeile, darunter `ValueText` und bei Verläufen ein `TrendChart`. Steht rechts oben ein `ChartModeToggle`, bekommt der Block `hasTool: true`. Neue Farben kommen nur über `Theme`, `Palette` oder `Topic` dazu, nicht als Einzelwert in einer Ansicht.

## Bildschirme

Unter `ios/App/Views/`. `RootView` hält die vier Seiten und die Tab-Leiste: Übersicht, Tag, Nacht, Analyse. Die App startet auf Übersicht. Die Kopfzeile jeder Seite zeigt das Datum oder den Zeitraum, den Hinweis auf Beispielwerte und zwei Knöpfe. Der Knopf Armband zeigt den Akkustand, „Verbunden“, „Verbindet“, „Sync …“ oder „Offline“ und öffnet das Blatt Armband. Der Knopf Profil öffnet das Blatt „Profil und Ziele“.

Sprünge laufen über `Navigator` in `Navigation.swift`. `open` wechselt die Seite. `openDay` wechselt zu Tag und scrollt zu „Puls heute“ oder „Bewegung“. `select` öffnet Analyse mit einer Kennzahl. `show` öffnet ein Blatt. Jeder Sprung zu einer Seite schließt ein offenes Blatt. Nach Mitternacht oder beim Öffnen an einem neuen Tag zeichnet die App die Seiten neu, damit Datum und Tagesdiagramme stimmen.

| Seite oder Blatt | Datei | Daten |
|---|---|---|
| Übersicht | `OverviewView.swift` | „Puls heute“ echt, aus `AppModel`. Sonst Beispielwerte. Schlaf- und Bewegungsziel aus dem Profil |
| Tag | `TodayView.swift` | „Puls heute“ echt, aus `AppModel`. Sonst Beispielwerte. Bewegungsziel aus dem Profil |
| Nacht | `SleepView.swift` | Beispielwerte. Schlafziel aus dem Profil |
| Analyse | `TrendsView.swift` | Beispielwerte für 7, 28 und 90 Tage. Schlafziel aus dem Profil |
| Blätter Erholung und Belastung heute | `DetailSheets.swift` | Beispielwerte |
| Blatt Armband | `BandView.swift` | echt, aus `AppModel` |
| Daten und Export | `DataExportView.swift` | echt, aus `AppModel`. Unterseite im Blatt Armband |
| Diagnose | `DiagnosticsView.swift` | echt, aus `AppModel`. Unterseite im Blatt Armband |
| Blatt Profil und Ziele | `SettingsView.swift` | echt, aus `ProfileStore` |

**Übersicht:** Titelbild mit dem Titel „Heute“. Darunter eine Zusammenfassung in Zeilen:

- Erholung öffnet das Blatt Erholung.
- Schlaf mit Schlafziel springt zu Nacht. Belastung mit dem eigenen Schnitt öffnet das Blatt Belastung heute.
- Puls heute springt zu Tag, Abschnitt „Puls heute“.
- HRV, Ruhepuls und Atmung springen zur Kennzahl auf Analyse.
- Bewegung diese Woche gegen das Wochenziel, mit Balken, springt zu Tag, Abschnitt „Bewegung“.

**Tag:** Titelbild mit der Erholung als Titel, sie öffnet das Blatt Erholung. Darunter Schlaf, HRV und Ruhepuls. Schlaf springt zu Nacht, HRV und Ruhepuls zur Kennzahl auf Analyse. Dann folgen die Abschnitte:

- Puls heute, siehe unten.
- Belastung mit dem eigenen Schnitt. Der Balken reicht bis zum doppelten Schnitt, die Markierung steht beim Schnitt. Der Abschnitt öffnet das Blatt Belastung heute.
- Bewegung der Woche gegen das Wochenziel, ein Wert pro Tag.
- Aktivierung in Ruhe von 7 bis 21 Uhr mit Legende und dem Hinweis auf Essen, Alkohol, Training und Infekte.

Puls heute und Bewegung schalten einzeln zwischen Linie und Balken um.

**Nacht:** Die Kopfzeile zeigt „Nacht auf“ und den Wochentag. Das Titelbild zeigt die Schlafdauer und springt zu Schlafdauer auf Analyse. Darunter Effizienz, Wachzeit und Aufwachen. Dann folgen die Abschnitte:

- Verlauf der Nacht mit Schlaffenster und Uhrzeiten.
- Schlafziel mit Balken. Der Abschnitt öffnet das Blatt „Profil und Ziele“.
- Werte der Nacht: Ruhepuls, HRV und Atmung. Jeder Wert springt zur Kennzahl auf Analyse.
- Regelmäßigkeit: Schlaffenster der letzten sieben Nächte und die Schwankung der Einschlafzeit.

Die Seite nennt keine Schwellen für Effizienz oder Regelmäßigkeit.

**Analyse:** Kein Titelbild, die Kopfzeile zeigt den Zeitraum. Darunter die Reiter 7, 28 und 90 Tage. Oben steht die gewählte Kennzahl groß: Titel, Umschalter Linie oder Balken, Wert, Diagramm und Hinweis.

- Schlafdauer und Belastung zeigen den Schnitt des Zeitraums, HRV, Ruhepuls und Atmung den letzten Wert („letzte Nacht“).
- HRV zeigt den Normalbereich als Band, Schlafdauer das Schlafziel als gestrichelte Linie.
- Die Belastung hat keine Einheit und keine feste Obergrenze, die Achse folgt den Werten.
- Darunter stehen unter „Letzte Werte“ alle fünf Kennzahlen mit kleiner Kurve und letztem Wert. Antippen wählt die Kennzahl und scrollt nach oben.
- Jede Kennzahl behält ihre Wahl zwischen Linie und Balken. Schlafdauer und Belastung starten als Balken, die übrigen als Linie.
- Tage ohne Wert bleiben im Liniendiagramm eine Lücke.

**Blätter Erholung und Belastung heute:** Beide tragen den Hinweis „Beispielwerte“.

- Erholung: Stufe in großer Schrift, HRV und Ruhepuls je gegen den eigenen Bereich, Knopf „HRV im Verlauf“.
- Belastung heute: Wert, Abstand zum eigenen Schnitt, Balken bis zum doppelten Schnitt mit Markierung beim Schnitt, Knopf „Belastung im Verlauf“.
- Die Knöpfe schließen das Blatt und öffnen die Kennzahl auf Analyse.

**Blatt Armband:** Der Titel ist der Name des gemerkten Armbands, ohne Armband „WHOOP 4.0“.

- Verbindung: Zustand in großer Serifenschrift. Ist Bluetooth nicht an, steht dort ein Hinweis. Darunter Akkustand und letzter Sync mit der Zahl der Datensätze.
- Schalter „Automatisch synchronisieren“, nur mit gemerktem Armband. Ein Hinweis bittet, die App nicht im App-Umschalter wegzuwischen.
- Der eine passende Knopf: „Mit … verbinden“ mit „Anderes Armband suchen“, „Armband suchen“, „Suche beenden“, „Abbrechen“ oder „Jetzt synchronisieren“. „Jetzt synchronisieren“ startet den Voll-Download ohne Rückfrage, so wie es der automatische Sync auch tut.
- Während der Suche eine Liste der gefundenen Armbänder. Antippen verbindet. In der Liste stehen nur Geräte, die den Dienst des Armbands melden oder genau `WHOOP <Seriennummer>` heißen (9 Buchstaben oder Ziffern).
- Letzte Syncs: die letzten fünf Voll-Downloads mit Uhrzeit, an früheren Tagen mit Datum, dazu Anlass, Datensätze und Dauer. Bei abgebrochenen steht der Grund im Akzent.
- Einstellungen: „Daten und Export“, „Profil und Ziele“ und „Diagnose“ öffnen Unterseiten im Blatt. Ist ein Export fällig, steht bei „Daten und Export“ rot „Export empfohlen“.
- „Armband trennen“ erscheint, solange eine Verbindung besteht oder aufgebaut wird. Die Zeile fragt nach und schaltet den automatischen Sync aus. Während eines Syncs ist sie gesperrt.

**Daten und Export** (Unterseite im Blatt Armband):

- Speicher: „Gespeichert“ mit der Größe der Datenbank in MB, Zahl der Pakete, letzter Export, Speicherort und Format „NDJSON · gzip“.
- Export: Knopf „Exportieren“, danach „Neu exportieren“. Während des Exports zählt die App die Pakete mit. Danach folgen „Datei teilen“ mit der Größe der Datei und die Kontrolle, „vollständig“ oder „UNVOLLSTÄNDIG“. Die Datei liegt nur lesbar, solange das iPhone entsperrt oder die Datei geöffnet ist. Beim Verlassen der Unterseite und beim Start der App löscht die App sie, danach steht dort wieder „Exportieren“. Verlässt man die Unterseite während des Exports, löscht die App die Datei, sobald er fertig ist. Er zählt dann nicht als letzter Export. Wird das iPhone gesperrt, bevor die Kontrolle die Datei wieder öffnen kann, steht dort „Export unterbrochen, weil das iPhone gesperrt war“.
- „Messprotokoll kopieren“ kopiert den Bericht der letzten Verbindung, nur auf diesem iPhone (nicht über Universal Clipboard) und für 10 Minuten.
- Ein Hinweis sagt, dass der Export die einzige Sicherung ist.

**Diagnose** (Unterseite im Blatt Armband): Verbindung mit Bluetooth, Status und Akku. Probe und Voll-Download von Hand, der Voll-Download mit Rückfrage. Während eines Downloads ein Knopf zum Abbrechen. Details des letzten Downloads, gespeicherte Pakete, Messprotokoll mit den letzten 60 Protokollzeilen, dazu Version, Build und Commit.

**Blatt Profil und Ziele:** Es öffnet über den Knopf Profil in der Kopfzeile und über das Schlafziel auf Nacht. Im Blatt Armband ist es eine Unterseite, dort ohne ✕, zurück geht es über die Leiste.

- Ziele: Schlafziel, Bewegung pro Woche, Schalter „Maximalpuls selbst festlegen“ und dann der eigene Maximalpuls.
- Über dich: Geschlecht (weiblich, männlich, keine Angabe), Geburtsjahr mit dem Alter daneben, Größe, Gewicht.
- Aus dem Profil berechnet: Maximalpuls, „Moderate Bewegung ab“ und „Ruheumsatz (nach Mifflin)“. Fehlt eine Angabe, steht dort „–“ und ein Hinweis, welche Angabe fehlt.
- Jede Änderung wird sofort gespeichert, schon beim Tippen. Die Tastatur hat eine Leiste mit „Fertig“. Dafür liegt das Blatt in einem `NavigationStack` mit ausgeblendeter Navigationsleiste.
- Formeln und Grenzen stehen in [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 8.5, der Ruheumsatz in Abschnitt 8.2.

**Statusleiste:** Hinter der Statusleiste liegt ein fester Streifen in der Farbe des oberen Bildrands, auf Analyse im Grund der Seite. Die Seite scrollt nicht unter die Uhr. Auf Tag ist der obere Rand hell, dort ist die Statusleiste dunkel. Auf den anderen Seiten ist sie hell. `RootView` setzt dafür `preferredColorScheme`. Die Blätter setzen über `sheetStyle()` selbst `.light`, damit Leiste, Tastatur und Rückfragen im hellen Blatt hell sind. Ob iOS beides so umsetzt, ist auf dem iPhone zu prüfen.

**Puls heute** steht auf Übersicht als Zeile und auf Tag als Abschnitt. Beide zeigen den letzten Minutenwert mit „jetzt“ oder „um HH:MM Uhr“. „jetzt“ steht, solange der letzte Minutenwert höchstens 15 Minuten alt ist. Übersicht zeigt dazu das Mittel je Stunde von 0 Uhr bis jetzt als kleine Kurve. Tag zeigt das Mittel je Stunde als Diagramm über den ganzen Tag von 40 bis 140 /min. Hinter jeder Stunde steht ihre Spanne von der tiefsten bis zur höchsten Minute, damit ein kurzer Lauf nicht im Mittel verschwindet (Wunsch von Micha, 20.12.2026). Darunter eine Legende und Tief, Mittel und Hoch des Tages. Gibt es heute noch keinen Minutenwert, steht dort „Noch keine Pulswerte heute“. Arbeitet die App gerade gespeicherte Daten durch, steht dort stattdessen „Pulswerte werden berechnet“. Die Rechnung steht in [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 3.5.

## Abgeleitete Daten

Die Auswertung rechnet nicht bei jedem Öffnen alle Originalpakete neu durch. `AppModel.refreshEvaluation()` liest nur die neu dazugekommenen Pakete, legt den Puls je Sekunde in der Tabelle `heart_seconds` ab und rechnet dann den heutigen Tag aus. Das läuft nach jedem fertigen Download im Vordergrund, beim Öffnen der App und nach Mitternacht.

- **Speicherformat:** Schema 2 der Datenbank, neue Tabellen `heart_seconds` (Sekunde, Puls) und `derive_state` (bis zu welchem Paket schon abgeleitet ist). Eine Datenbank mit Schema 1 bekommt die Tabellen beim ersten Öffnen, die Originalpakete bleiben unverändert.
- **Ablauf:** in Stücken zu 2.000 Paketen, jedes Stück in einer eigenen Transaktion. Ein laufender Sync wartet so höchstens auf ein Stück. Wird die App mittendrin beendet, macht der nächste Lauf am gesicherten Punkt weiter.
- **Erster Start nach dem Update:** arbeitet alle bisher gespeicherten Pakete nach, die ältesten zuerst. Das kann bei vielen Tagen ein paar Minuten dauern. Bis dahin steht bei „Puls heute“ „Pulswerte werden berechnet“, der heutige Tag erscheint erst danach.
- **Formatversion:** Abgeleitet werden nur Datensätze der Version 24, bei der Zeit und Puls am eigenen Armband bestätigt sind. Andere Versionen bleiben in den Originalpaketen, die App schreibt ihre Zahl ins Messprotokoll.
- **Neu berechnen:** Abgeleitete Tabellen lassen sich jederzeit leeren (`resetDerived()`) und aus den Originalpaketen neu aufbauen, etwa wenn sich eine Rechnung ändert. In der App gibt es dafür noch keinen Knopf.
- **Größe:** etwa 1 MB pro Tag, gegenüber rund 9 MB Originalpaketen. Die Größe der ganzen Datenbank, Originalpakete und abgeleitete Tabellen zusammen, steht jetzt unter „Daten und Export“ in der Zeile „Gespeichert“ (`SQLiteStore.databaseBytes()`).

## Export-Erinnerung

Die Datenbank ist von Backups ausgenommen. Der Export ist deshalb die einzige Sicherung, und die App zeigt, wann der letzte vollständige Export war.

- **Datum:** Nach einem Export mit vollständiger Kontrolle merkt sich die App Datum und Uhrzeit in `UserDefaults` (`ExportDefaults.lastExportAt` in `AppModel.swift`). Ein unvollständiger oder fehlgeschlagener Export zählt nicht. Das Datum gilt ab dem Erstellen der Datei, nicht ab dem Sichern in Dateien. Der Hinweis unter den Knöpfen sagt das.
- **Anzeige:** Unter „Daten und Export“ zeigt die Zeile „Letzter Export“ Datum und Uhrzeit oder „Noch kein Export“.
- **Fällig:** `ExportReminder.isDue` in BandKit. Ein Export ist fällig, wenn es noch keinen gab, wenn der letzte 7 Tage oder älter ist oder wenn sein Datum in der Zukunft liegt, etwa nach einer verstellten Uhr. `AppModel.exportDue` verlangt zusätzlich gespeicherte Pakete. Ohne Daten gibt es keine Warnung.
- **Warnung:** Ist ein Export fällig, steht „Letzter Export“ rot im Akzent des Blatts, darunter „Export empfohlen“. Die Zeile „Daten und Export“ im Blatt Armband zeigt dann ebenfalls rot „Export empfohlen“.
- Getestet in `ExportReminderTests.swift`.

## Beispielwerte

`ios/App/Sample/SampleData.swift` liefert feste Zahlen und Reihen. Nichts davon ist gemessen. Die Reihen auf Analyse entstehen aus Wellen und einem festen Muster, damit die Diagramme bei jedem Start gleich aussehen. Jeder Wert hängt am Alter des Tags, nicht am Zeitraum. Deshalb zeigen 7, 28 und 90 Tage für denselben Tag denselben Wert. Der Wert von heute ist der Beispielwert, den auch Übersicht, Tag und Nacht zeigen. Sobald eine Auswertung gebaut ist, liest die Seite sie statt der Beispielwerte, und der Hinweis in der Kopfzeile ändert sich oder fällt weg. Ist keine Seite mehr auf Beispielwerte angewiesen, wird die Datei gelöscht.

## Profil

`ios/App/Model/ProfileStore.swift` lädt und speichert das Profil als `profil.json` im Ordner „Daten“ neben der Datenbank: nur auf diesem iPhone, von Backups ausgenommen, gleiche Dateischutz-Klasse. Größe, Gewicht und Geburtsjahr sind Gesundheitsdaten und gehören deshalb nicht in `UserDefaults`. Die Datei ist erst nach dem ersten Entsperren lesbar. Startet iOS die App vorher im Hintergrund, bleibt das Profil im Speicher leer, wird nie über die Datei geschrieben und beim nächsten Öffnen der App neu gelesen. Lässt sich die Datei gar nicht lesen, zeigt das Blatt „Profil und Ziele“ einen Hinweis und speichert keine Änderungen. Das Profil selbst (`Profile`) und die Formeln (`ProfileEstimates`) liegen in BandKit und sind unter Linux getestet. Berechnet werden Maximalpuls, die Grenze der moderaten Bewegung und der „Ruheumsatz (nach Mifflin)“, auf 10 kcal gerundet.

## Prüfung auf dem iPhone

Den Code in `ios/App/` kann lokal niemand kompilieren, er wird erst im Build in GitHub Actions geprüft. Nach dem Build von 0.7.0:

1. Tabs: Übersicht, Tag, Nacht und Analyse wechseln, die App startet auf Übersicht. Jeder Sprung landet richtig: Erholung und Belastung öffnen ihre Blätter, Schlaf springt zu Nacht, Puls heute und Bewegung springen zum Abschnitt auf Tag. HRV, Ruhepuls, Atmung und die Werte der Nacht öffnen die Kennzahl auf Analyse. Das Schlafziel auf Nacht öffnet das Profil. Die Knöpfe in den Blättern Erholung und Belastung schließen das Blatt und öffnen Analyse.
2. Titelbilder: scharf, sinnvoll beschnitten, ohne Kante zum Grund. Statusleiste: auf Tag dunkle Schrift, auf den anderen Seiten helle. Die Seite scrollt nicht unter die Uhr.
3. Diagramme: Antippen und Ziehen zeigen Linie, Punkt und Beschriftung mit Datum und Wert oder „Keine Daten“. Die Seite scrollt dabei nicht ungewollt mit. Linie und Balken auf Tag und Analyse umschalten. Analyse mit 7, 28 und 90 Tagen: Der Wert eines Tages ist in allen Zeiträumen gleich.
4. Blatt Armband: verbinden, „Jetzt synchronisieren“, der automatische Sync verbindet von selbst. „Letzte Syncs“ füllt sich. „Armband trennen“ fragt nach und schaltet den automatischen Sync aus.
5. Daten und Export: „Gespeichert“ zeigt MB. Exportieren, „Datei teilen“, die Kontrolle meldet „vollständig“. Unterseite verlassen und wieder öffnen: Dort steht wieder „Exportieren“, „Letzter Export“ ist unverändert. Danach steht bei „Letzter Export“ das Datum. Vor dem ersten Export steht „Letzter Export“ rot mit „Export empfohlen“, ebenso die Zeile „Daten und Export“ im Blatt Armband.
6. Diagnose: Probe, Version zeigt 0.7.0.
7. Profil: Jede Angabe ist sofort gespeichert, auch nach dem Schließen mitten im Tippen und nach einem Neustart der App. Die Tastaturleiste zeigt „Fertig“, über die Kopfzeile und im Blatt Armband. Rechenbeispiel: weiblich, Geburtsjahr 1986 (40 Jahre), 165 cm, 60 kg ergibt Maximalpuls 180, moderate Bewegung ab 108 (mit dem angenommenen Ruhepuls 60) und Ruheumsatz 1.270 kcal.
8. Schlafziel und Bewegungsziel ändern: Übersicht, Tag, Nacht und Analyse zeigen das neue Ziel.
9. Hintergrund-Sync läuft wie in 0.4.1 weiter.
10. Puls heute auf Übersicht und Tag: Steht „Pulswerte werden berechnet“, verschwindet es, sobald die alten Daten nachgearbeitet sind. Danach folgt der Verlauf bis zur aktuellen Stunde. Tief, Mittel und Hoch sind plausibel. Die höchste Spanne im Diagramm reicht bis zum Hoch des Tages, Antippen einer Stunde zeigt Mittel und Spanne. Nach einem Sync wird das Diagramm länger, und „jetzt“ steht beim Wert, solange der letzte Minutenwert höchstens 15 Minuten alt ist.
11. Ein Sync während des Nacharbeitens läuft ohne Abbruch durch.
12. Uhrzeit des Armbands: Im Messprotokoll antwortet SET_CLOCK im Handshake, und beim nächsten Verbinden zeigt die HELLO-Antwort eine gültige Uhr. Danach kommen wieder Datensätze ([protokoll.md](protokoll.md#uhrzeit-des-armbands)).
13. VoiceOver und große Schrift stichprobenartig: Kopfzeile, Tab-Leiste, ein Diagramm mit Wischen nach oben und unten, das Blatt „Profil und Ziele“. Titel in Serifenschrift wachsen mit.
14. App-Icon: auf dem Home-Bildschirm, in der Suche und in den Einstellungen das Bild mit Bergkamm und Sonne, nicht das leere Standard-Icon.

## Offen

- Echte Auswertungen für Schlaf, HRV, Ruhepuls, Belastung, Bewegung und Aktivierung. Sie ersetzen die Beispielwerte Abschnitt für Abschnitt. Welche Felder der Datensätze tragen, steht in [feldcheck.md](feldcheck.md), die Reihenfolge in [fahrplan.md](fahrplan.md).
- Erst auf dem iPhone prüfbar:
  - Statusleiste: ob `preferredColorScheme` in `RootView` sie auf Tag dunkel und sonst hell macht. Blätter: ob Tastatur und Rückfragen dunkel sind und die Seite dahinter ihr Farbschema behält. Eingabefelder im Profil gut lesbar, Grund des Blatts von der Seite dahinter zu unterscheiden.
  - WebP: ob `UIImage(contentsOfFile:)` die Titelbilder lädt. Fehlt ein Bild, bleibt nur die Farbe des oberen Rands.
  - Schrift: ob iOS `IowanOldStyle-Roman` findet und große Schrift sauber umbricht. Ohne die Schrift nimmt SwiftUI still die Systemschrift.
  - Ziehen im Diagramm: ob `chartXSelection` in der `ScrollView` mit dem Scrollen der Seite kollidiert.
