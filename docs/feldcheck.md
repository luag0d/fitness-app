# Feld-Check der Rohdaten

**Stand:** 19.12.2026. Der erste Lauf mit echten Exporten ist ausgewertet, Ergebnis unten.

## Wozu

Gesichert sind in den Datensätzen des Armbands bisher nur die Zeit und der Puls. Schlaferkennung, bewegungslose Fenster, Tragezeit und HRV brauchen weitere Felder, deren Lage und Format nur aus wearable stammen: RR-Intervalle, Lage, Hautkontakt (siehe [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 2, und [protokoll.md](protokoll.md)). Bevor darauf Auswertungen entstehen, prüft der Feld-Check an eigenen Daten, ob die Felder tragen.

## Aufruf

```bash
scripts/feldcheck.sh <pfad/zum/export.ndjson.gz>
```

- Export in der App unter Armband, „Daten“, erstellen und auf den PC kopieren. Er sollte mindestens eine Nacht und einen Tag umfassen.
- **Die Datei gehört nicht ins Repo.** Das Skript bricht ab, wenn sie im Repo liegt, auch über einen Symlink. Pfade mit Doppelpunkt lehnt es ab, weil Docker sie nicht einbinden kann.
- Das Programm läuft im selben Docker-Image wie `scripts/swift-test.sh`, ohne Netz (`--network none`). Die Exportdatei wird nur lesend eingebunden.
- Zeitzone für die Einteilung in Nacht und Tag: `Europe/Berlin`, änderbar mit `FELDCHECK_TZ=…`.
- Code: `ios/Packages/BandKit/Sources/fieldcheck/main.swift`. Es liest die Datensätze mit `Exporter.forEachRecord`, der sie mit `RecordReader` zusammensetzt wie die App. Dieselbe Funktion nutzt der [Schlaf-Check](schlafcheck.md).

## Ausgabe

Nur Zusammenfassungen, keine einzelnen Messwerte. Nacht heißt 0 bis 5 Uhr, Tag 10 bis 20 Uhr, jeweils nur Sekunden mit Puls über 0.

Damit auch ein Export über Wochen in den Speicher passt, behält das Programm von jedem Datensatz nur Zeit, Puls, RR-Kennzahlen und das Byte an Offset 55. Ganze Frames hält es nur für eine gleichmäßig verteilte Stichprobe von 100.000 bis 200.000 Datensätzen. Die Abschnitte 5 und 7 rechnen mit dieser Stichprobe, alle anderen mit allen Datensätzen. Eine Zeile, die kein gültiges JSON ist, bricht den Lauf mit einer Fehlermeldung ab, damit ein beschädigter Export nicht vollständig aussieht.

| Abschnitt | Inhalt | Woran ein Feld trägt |
|---|---|---|
| 1. Überblick | Pakete, Frames, CRC-Fehler, Datensätze, Formatversionen, Frame-Längen, doppelte Zeitstempel, Zeitraum | Version 24 durchgehend, keine CRC-Fehler |
| 2. Lücken | Abstände der Zeitstempel bis 5 s, Lücken nach Länge, längste Lücke | Abstand fast immer 1 s |
| 3. Puls | Anteil Puls 0, Verteilung, Median nachts und tagsüber | nachts niedriger als tagsüber |
| 4. RR-Intervalle | Anzahl je Datensatz, Anteil außerhalb 300 bis 2.000 ms, Abgleich von 60.000 ÷ mittlerem RR mit dem Puls, Summe je Datensatz, Überlappung mit der Sekunde davor | Abgleich überwiegend innerhalb ±5 Schläge/min, Summe nahe 1.000 ms |
| 5. Lage | ab Offset 40 als 3 × float32 und als 3 × int16: Betrag und Streuung nachts und tagsüber, dazu eine Suche über alle Offsets | Betrag nahezu konstant (Erdbeschleunigung), die einzelnen Achsen ändern sich |
| 6. Hautkontakt | Werte an Offset 55, je Wert Anteil Puls 0 und Anteil nachts | ein Wert fällt mit Puls 0 und Ladezeiten zusammen |
| 7. Bytekarte | je Offset: konstant, wenige Werte oder viele | Hilfe für weitere Felder |

Offsets zählen ab dem Beginn des Frames, wie in [protokoll.md](protokoll.md).

## Ergebnis vom 19.12.2026

Nur Befunde, keine Messreihen. Bestätigte Felder stehen auch in [protokoll.md](protokoll.md) und in der Tabelle in [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 2.

**Grundlage:** ein Export der iOS-App 0.5.0 vom 10.12.2026 mit 66,9 Stunden am Stück, drei Nächten und knapp 248.000 Datensätzen. Drei weitere Exporte enthielten nur 20 Minuten, 2 Minuten oder keinen einzigen Datensatz (siehe Uhrzeit).

Die Abschnitte 3, 4 und 6 rechnen über beide Formatversionen, und Version 25 verfälscht dort Puls und RR-Anzahl (siehe [offene-funde.md](offene-funde.md)). Diese Kennzahlen wurden deshalb einmalig mit einem Hilfsprogramm außerhalb des Repos je Version nachgezählt. Die Tabelle nennt die Werte für Version 24.

| Feld | Befund | Stand |
|---|---|---|
| Frames | keine CRC-Fehler, keine verworfenen Bytes | trägt |
| Zeit (11) | Abstand fast immer 1 s, Lücken nur, wenn das Armband nichts aufzeichnet (siehe Tragezeit) | trägt |
| Formatversion (`seq`) | 96,9 % Version 24 mit 104 Bytes, 3,1 % Version 25 mit 84 Bytes (siehe unten) | neu |
| Puls (21) | kein Wert unter 30 und keiner bei 255, Puls 0 nur in 70 Datensätzen. Minutenwerte durchweg plausibel, nachts niedriger als tagsüber | trägt |
| RR-Intervalle (22, ab 23) | 1 % außerhalb 300 bis 2.000 ms, der Median passt zum Puls, kaum Überlappung mit der Sekunde davor (0,9 %). Nachts haben 78 % der Sekunden ein gültiges Intervall | plausibel |
| Lage (40, 44, 48) | 3 × float32 LE in g: Betrag nachts im Median 1,03 mit 3 % Streuung, die einzelnen Achsen ändern sich. Als int16 gelesen schwankt der Betrag stark | trägt |
| Bytes 56 bis 67 | in jedem Datensatz eine exakte Kopie der Bytes 40 bis 51 | neu |
| Hautkontakt (55) | kein Wert fällt mit Puls 0 zusammen. Die häufigsten Werte unterscheiden sich nur in Bit 7 | trägt nicht |
| Byte 77 | zu 98,4 % Wert 1, sonst 0, ohne Zusammenhang mit Puls 0 | unbekannt |

**RR gegen Puls:** 60.000 ÷ mittleres RR liegt bei 47 % der Sekunden höchstens 5 Schläge/min neben dem Puls, bei 70 % höchstens 10. Das Kriterium „überwiegend innerhalb ±5“ ist damit knapp verfehlt. Ein RR-Intervall ist aber ein einzelner Herzschlag, der Puls ein von der Firmware geglätteter Wert, und schon die normale Schwankung von Schlag zu Schlag macht in Ruhe einige Schläge/min aus. Ob die Intervalle für die HRV taugen, zeigt erst der RMSSD der Nächte (Etappe 3 im [Fahrplan](fahrplan.md)).

**Version 25:** Etwa alle 20 Minuten kommt für rund eine Minute zusätzlich ein Datensatz der Version 25, mit denselben Zeitstempeln wie Version 24. An 21 steht dort kein Puls (überwiegend Werte von 1 bis 29), an 22 keine RR-Anzahl. Der Inhalt ist unbekannt. Weil die App nur Version 24 auswertet, fehlt dadurch keine Sekunde.

**Doppelte Zeitstempel:** 16.879. Davon sind 7.539 die Paare aus Version 24 und 25. Die übrigen rund 9.300 haben dieselbe Version, stammen aus derselben Sitzung und unterscheiden sich im Inhalt. Die Ursache ist offen. „Puls heute“ nimmt den zuletzt gelesenen Wert.

**Tragezeit:** In den 66,9 Stunden fehlen Daten nur in 16 Lücken, die sechs längsten dauern 11 bis 63 Minuten. Während der längsten Lücke liefen zwei Downloads, die keinen einzigen Datensatz brachten. Das Armband zeichnet in solchen Zeiten also nichts auf, statt Puls 0 zu speichern. Vermutlich war es abgelegt, das bestätigt Micha noch. Die Tragezeit lässt sich damit aus den Lücken ablesen, Byte 55 wird dafür nicht gebraucht (Plan B im [Fahrplan](fahrplan.md)).

**Uhrzeit:** Im Export vom 19.12. stand die Uhr des Armbands auf 1971. Die Ereignisse im Speicher zeigen den Ablauf: In der Nacht zum 18.12. war der Akku leer, am 19.12. startete das Armband am Ladegerät neu und meldete den Verlust der Uhr. 96 Blöcke enthielten danach nur Konsolenlogs, Ereignisse und Metadaten, aber keinen einzigen Datensatz. Ohne gültige Uhrzeit zeichnet das Armband also keine Biometrie auf, wie wearable es beschreibt. In der ersten Sitzung im Export der Web-App am 06.12. war das genauso, nach Monaten ohne Laden. Die Uhr stellte damals nicht das SET_CLOCK der Web-App, sondern ein anderes Gerät, das sich zwischen zwei Sitzungen der App verbunden hatte. Vermutlich war es die offizielle WHOOP-App, die laut [phase-1-verbindungstest.md](phase-1-verbindungstest.md) damals noch installiert war. Das SET_CLOCK der App hat die Uhr in keinem Export gestellt, am 19.12. weder in derselben Verbindung noch nach neuem Verbinden. Erst die 9-Byte-Form stellt sie, seit dem Abend des 19.12. zeichnet das Armband wieder auf. Einzelheiten in [protokoll.md](protokoll.md#uhrzeit-des-armbands).

### Offen

- Micha bestätigt, dass die Lücken Zeiten sind, in denen das Armband abgelegt war.
- Ursache der doppelten Sekunden mit gleicher Version.
- Inhalt von Version 25, Byte 77 und den Rohwerten ab 68.
- Feld-Check nur über Version 24 rechnen lassen ([offene-funde.md](offene-funde.md)).
