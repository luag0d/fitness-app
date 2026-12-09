# Schritt 3: Sync im Vordergrund (native App)

Ziel: Die native App kann alles, was die Web-App in Bluefy konnte: koppeln, Handshake, Probe, Voll-Download mit Quittung erst nach dem Speichern, Export. Erst danach kommen der Sync im Hintergrund (Schritt 4) und das Entfernen der Web-App (Schritt 3a).

## Was die App macht

- **Armband suchen:** Die App zeigt Armbänder, die ihren Dienst oder den bekannten Namen senden, und solche, die iOS schon verbunden hat. Das gewählte Armband merkt sie sich, danach reicht „Mit … verbinden“.
- **Verbinden:** Dienste suchen, Benachrichtigungen auf den drei Kanälen einschalten, dann ein bestätigter Schreibzugriff mit `GET_BATTERY_LEVEL`. Der löst das Koppeln aus. Danach läuft der Handshake **genau einmal** pro Verbindung. Jede neue Verbindung bekommt eine neue Sitzung.
- **Probe:** lädt den ersten Block und quittiert nichts.
- **Voll-Download:** Jeder Block wird erst in SQLite committet (WAL, `synchronous=FULL`), dann quittiert. Scheitert das Speichern, geht keine Quittung raus und der Download bricht ab. Das Armband behält den Block.
- **Speicher:** `Application Support/Daten/fitness.sqlite`. Der Ordner ist von iCloud- und Computer-Backups ausgenommen, die Daten liegen also nur auf diesem iPhone. Gesichert wird über den Export.
- **Export:** alle Originalpakete und Sitzungsberichte als `fitness-export-JJJJ-MM-TT-HHMM.ndjson.gz`. Die Zeilen sind aufgebaut wie im Export der Web-App, der Formatname lautet `fitness-app-export` (Version 1). Nach dem Schreiben liest die App die Datei zurück und zählt die Zeilen („Kontrolle“).
- **Messprotokoll:** Bericht der Sitzung als JSON in die Zwischenablage, mit denselben Kennzahlen wie die Web-App 0.2.0 (Zeitanteile pro Block, Datensatzrate, Hochrechnung pro Tag).
- Während eines Downloads bleibt das Display an. Im Hintergrund läuft in diesem Schritt noch nichts: Wechselst du die App, kann die Verbindung abbrechen. Gespeichert ist dann alles bis zum letzten Commit, quittiert nur, was gespeichert war.

## Vorbereitung

- Build aus GitHub Actions installieren, siehe [ios-installation.md](ios-installation.md).
- **Bluefy schließen** (Tab mit der Web-App zu), damit sie die Verbindung nicht hält.
- Armband tragen, Akku über 20 %.

## Ablauf

1. **App öffnen.** iOS fragt einmal nach Bluetooth: erlauben. „Bluetooth: an“ sollte stehen.
2. **Armband suchen**, das Armband antippen. Ist es schon mit dem iPhone verbunden, steht „schon verbunden“ statt der Signalstärke.
   - Taucht nichts auf: notieren, ob in Einstellungen → Bluetooth ein Gerät steht.
3. Status geht über „Verbinde …“ und „Koppeln und Handshake …“ auf **„Bereit“**, dazu der Akku in Prozent. Erscheint ein Kopplungsdialog von iOS: „Koppeln“ tippen und notieren.
4. **Probe starten.** Erwartet: „Download beendet: Probe fertig, nichts quittiert“. Nur Firmware-Logs im ersten Block ergeben 0 Datensätze, das ist kein Fehler.
   - Steht „Uhr des Armbands: zu alt“ oder „in der Zukunft“: hier aufhören und das Messprotokoll schicken.
5. **Export erstellen**, dann **Datei teilen** → „In Dateien sichern“ → „Auf meinem iPhone“. Die Kontrolle muss „vollständig“ melden.
6. **Voll-Download starten …** und bestätigen. App offen lassen, bis „Download beendet: fertig, alle Blöcke gespeichert und quittiert“ oder „keine Daten mehr vom Armband (Leerlauf)“ kommt. Bei Problemen „Download abbrechen“.
7. **Messprotokoll kopieren** und weitergeben.
8. App schließen und wieder öffnen: **„Mit … verbinden“** muss ohne Suche klappen.

## Vorlage für die Ergebnisse

| Frage | Ergebnis |
|---|---|
| Datum, App-Build (Version, Build, Commit), iOS-Version | |
| Armband in der Suche sichtbar? Name, „schon verbunden“? | |
| Kopplungsdialog von iOS? | |
| Zeit bis „Bereit“, Akku | |
| Handshake: wie viele Antworten? | |
| Probe: Datensätze, Dauer | |
| Uhr des Armbands plausibel? | |
| Export: Größe, Kontrolle vollständig, in der Dateien-App? | |
| Voll-Download: Blöcke, Datensätze, Daten von–bis | |
| Voll-Download: Dauer, Rate, Hochrechnung pro Tag | |
| Vergleich zur Web-App: schneller, gleich, langsamer? | |
| Wiederverbinden ohne Suche geklappt? | |

## Ergebnis vom 09.12.2026 (Version 0.3.0, Build 2, `f82ad46`)

WHOOP 4.0 (`WHOOP 4C2529814`), iOS 27.2, installiert mit iloader.

| Frage | Ergebnis |
|---|---|
| Armband in der Suche sichtbar? | ja, als `WHOOP 4C2529814` |
| Kopplungsdialog von iOS? | ja, einmal beim ersten Verbinden |
| Zeit bis „Bereit“, Akku | Verbindung nach 3,1 s, bereit nach 4,8 s (Web-App: 8,3 s). Akku 90,3 %. |
| Handshake | genau einmal, 5 von 6 Antworten. Nur `SET_CLOCK` antwortet nicht, wie in der Web-App. |
| Probe | 1 Block, 50 Datensätze, 5,3 KB in 0,6 s, nichts quittiert |
| Uhr des Armbands | plausibel (`ok`) |
| Export | erstellt, Kontrolle vollständig |
| Voll-Download | `fertig`: 3687 Blöcke, 175.582 Datensätze, 19,4 MB, Daten vom 07.12. 18:35 bis 09.12. 17:30 (≈ 47 h, ≈ 1 Datensatz pro Sekunde) |
| Datensicherheit | 0 CRC-Fehler, 0 verworfene Bytes. Alle 199.997 Pakete gespeichert, 0 offen. 3687 Quittungen, jede erst nach dem Commit. |
| Dauer und Zeitanteile | 44,8 min. Übertragung 82 % (≈ 600 ms pro Block), Quittung 16 % (≈ 120 ms), Lücken 0,8 %, Speichern 0,3 % (≈ 2 ms) |
| Durchsatz, Hochrechnung | 7,2 KB/s, 65,8 Datensätze pro Sekunde, 109 B pro Datensatz. **Ein Tag ≈ 22 min Sync und ≈ 9 MB.** |
| Vergleich zur Web-App | gleich schnell (Web-App 7,1–7,5 KB/s, ≈ 65 Datensätze pro Sekunde) |
| Wiederverbinden ohne Suche | klappt. Wunsch: Die App soll die Verbindung von selbst halten bzw. wieder aufbauen. |

**Entscheidung: trägt.** Die native App kann alles, was die Web-App konnte, und hält „erst speichern, dann quittieren“ ein. Das Speichern in SQLite kostet praktisch nichts. Die Grenze ist die Übertragung des Armbands, nicht die App.

Folgen für Schritt 4:

- 22 Minuten Sync pro Tag am Stück sind unpraktisch. Der Sync im Hintergrund sollte über den Tag verteilt in kleinen Stücken laden.
- Die App soll von selbst verbunden bleiben und nach einem Abbruch wieder verbinden, ohne dass jemand „Verbinden“ tippt.

Die Daten in der nativen App beginnen am 07.12. 18:35. Alles davor hat die Web-App schon quittiert. Es liegt nur noch in Bluefy und muss vor Schritt 3a exportiert werden.

## Danach

- Klappt der Voll-Download: einen **letzten Export aus Bluefy** in der Dateien-App sichern und Bescheid geben. Dann wird die Web-App entfernt (Schritt 3a).
- Schritt 4 bringt den Sync im Hintergrund.
