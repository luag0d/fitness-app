# Feld-Check der Rohdaten

**Stand:** 10.12.2026. Das Prüfprogramm ist gebaut und an künstlichen Daten getestet. Der erste Lauf mit einem echten Export steht aus.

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
- Code: `ios/Packages/BandKit/Sources/fieldcheck/main.swift`. Es liest den Export mit `Exporter.forEachNotification` und setzt die Datensätze mit `RecordReader` zusammen, wie die App.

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

## Ergebnis

Steht aus. Nach dem ersten Lauf werden hier die Befunde eingetragen, nur als Beschreibung, ohne Messreihen. Bestätigte Felder wandern in [protokoll.md](protokoll.md) und in die Tabelle in [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 2.
