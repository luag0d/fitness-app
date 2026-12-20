# Schlaf-Check an eigenen Nächten

**Stand:** 20.12.2026. Das Werkzeug ist fertig, die Prüfnächte stehen noch aus.

## Wozu

Die Schlaferkennung (berechnungsgrundlagen.md 4.1 bis 4.6) ist für eine Messung pro Sekunde am WHOOP nicht belegt. Mehrere Grenzen sind eigene Festlegungen, und welche Achse senkrecht zur Haut steht, ist unbekannt. Bevor die Seite Nacht echte Werte zeigt, rechnet dieses Werkzeug eigene Nächte aus einem Export nach und vergleicht sie mit Notizen. Es nutzt genau die Funktionen der App (`SleepNights.evaluate` in BandKit).

## Nächte notieren

5 bis 7 Nächte, jeweils am Morgen eine Zeile in einer Textdatei (UTF-8), **außerhalb des Repos**:

```text
# Morgen;eingeschlafen;aufgewacht;ohne Armband
2026-12-21;23:30;06:50;07:00-07:20 Dusche
2026-12-22;00:15;07:05;18:00-19:10 Laden, 07:10-07:25 Dusche
2026-12-23;23:50;06:40;
```

- Datum ist der Morgen des Aufwachens.
- Eingeschlafen ab 12:00 gilt für den Vorabend, sonst für den Morgen.
- Zeiten ohne Armband sind optional, mit Komma getrennt, je `HH:MM-HH:MM` und auf Wunsch ein Text dahinter. Sie liegen am Datum der Zeile. Geht ein Zeitraum über Mitternacht, endet er am Folgetag.
- Zeilen mit `#` sind Kommentare. Eine Kopfzeile ist erlaubt, wenn ihr erstes Feld Buchstaben und keine Ziffer enthält.
- Fehlerhafte Zeilen meldet das Werkzeug mit ihrer Nummer und überspringt sie.

Danach in der App unter Armband, „Daten“, einen Export erstellen und auf den PC kopieren, ebenfalls außerhalb des Repos.

## Aufruf

```bash
scripts/schlafcheck.sh <pfad/zum/export.ndjson.gz> [pfad/zu/notizen.csv]
```

- Wie beim Feld-Check: Docker ohne Netz, beide Dateien nur lesend eingebunden. Das Skript bricht ab, wenn eine Datei im Repo liegt, auch über einen Symlink.
- Zeitzone: `Europe/Berlin`, änderbar mit `FELDCHECK_TZ=…`.
- Code: `ios/Packages/BandKit/Sources/sleepcheck/main.swift`, Notizen in `SleepDiary.swift`. Die Lage rundet das Werkzeug wie der Speicher der App auf 1/10.000 g, damit es mit denselben Werten rechnet.

## Ausgabe

Keine Rohwerte, aber Uhrzeiten einzelner Nächte. **Auch die Ausgabe ist Gesundheitsdaten und gehört nicht ins Repo.**

| Abschnitt | Inhalt |
|---|---|
| Überblick | Pakete, Sekunden mit Lage und Puls, Sekunden mit einem Betrag der Lage unter 0,5 g (Hinweis auf Nullen vom Armband) |
| Nächte | je Morgen das Fenster aus der Lage (Achse z) und aus dem Puls, Schlaf, Wachzeit, Aufwachphasen, Effizienz, Schwelle roh, begrenzt und angewandt, ob die Regel 18 bis 18 Uhr griff, Lücken im Fenster, „unsicher“ |
| Achsen | das Fenster auch mit Achse x und y, dazu Median und MAD des Betrags der Lage im Schlaf (Frage nach der Kalibrierung) |
| Tragezeit | je Tag getragene Stunden, Lücken über 60 s, längste Lücke |
| Über alle Nächte | wie oft die Schwelle unter 0,13° oder über 0,50° lag, Streuung der Einschlafzeit über die letzten 7 Nächte wie in der App, SRI |
| Notizen | je Nacht und Verfahren die Abweichung erkannt minus notiert, dann je Verfahren mittlere absolute und mittlere Abweichung |
| Ohne Armband | je notierter Zeit, wie viel davon eine Lücke in den Daten ist, und Lücken über 5 min ohne Notiz |

Maßstab: Im Schlaflabor liegt das Verfahren nach van Hees beim Einschlafen und Aufwachen etwa 20 bis 40 Minuten daneben (4.2).

## Was danach eingestellt wird

- Achse senkrecht zur Haut
- Lückenbrücke der Tragezeit (60 s)
- Grenze für „unsicher“ (60 min)
- Ober- und Untergrenze der Schwelle
- gegebenenfalls eine Kalibrierung der Lage

## Ergebnis

Steht noch aus. Hier kommen nur Zusammenfassungen hin, keine Zeiten einzelner Nächte, denn das Repo ist öffentlich.
