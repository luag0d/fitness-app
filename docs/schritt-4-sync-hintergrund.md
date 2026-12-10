# Schritt 4: Sync im Hintergrund (native App, ab 0.4.0)

Ziel: Die App bleibt von selbst mit dem Armband verbunden und lädt die Daten im Hintergrund in kleinen Stücken, auch wenn das iPhone gesperrt ist. Niemand muss mehr „Verbinden“ oder „Voll-Download“ tippen.

Grundlage ist der Test von Schritt 3 (siehe [schritt-3-sync-vordergrund.md](schritt-3-sync-vordergrund.md)): Ein Tag Daten braucht rund 22 Minuten Übertragung. Am Stück ist das unpraktisch, verteilt auf den Tag geht es nebenbei.

## Wie iOS die App im Hintergrund laufen lässt

iOS gibt einer App im Hintergrund keine Zeitgeber. Sie wird nur kurz geweckt, wenn etwas passiert. Solange ein Download läuft, kommen laufend Pakete, und die App bleibt wach. Die App nutzt deshalb jedes Wecken als **Anlass**. Ob ein Voll-Download startet, entscheidet `AutoSyncPolicy` in `ios/Packages/BandKit/Sources/BandKit/AutoSync.swift`:

| Anlass | Bedeutung | Sync, wenn der letzte vollständige Sync älter ist als |
|---|---|---|
| Verbindung (`connected`) | neue Verbindung steht, Handshake fertig | immer |
| App geöffnet (`foreground`) | App kommt in den Vordergrund | 5 min |
| Armband aktiv (`bandActivity`) | Paket vom Armband außerhalb eines Downloads, höchstens einmal pro Minute gemeldet | 15 min |
| Hintergrund (`backgroundRefresh`) | Hintergrund-Aktualisierung von iOS, Zeitpunkt bestimmt iOS | 15 min |
| von Hand (`manual`) | Knopf „Voll-Download starten“ | immer |

Bis Version 0.4.0 galten im Hintergrund 30 Minuten, ab 0.4.1 sind es 15. Ein gescheiterter Versuch wird frühestens nach 5 Minuten wiederholt. Als „vollständig“ zählt ein Voll-Download, der mit „fertig“ oder „Leerlauf“ endet.

## Was die App macht

- **Verbunden bleiben:** Bei eingeschaltetem „Automatisch synchronisieren“ stellt die App für das gemerkte Armband einen Verbindungsauftrag **ohne Zeitlimit**. iOS verbindet von selbst, sobald das Armband in Reichweite ist, auch bei gesperrtem iPhone. Nach jeder Trennung stellt die App den Auftrag sofort neu.
- **Nach Fehlern warten:** Kommt eine Verbindung nicht bis „Bereit“, etwa weil der Handshake scheitert, wartet die App vor dem nächsten Versuch 0 s, 5 s, 30 s, 2 min und danach jeweils 5 min.
- **Handshake genau einmal pro Verbindung:** Auf einer Verbindung laufen beliebig viele Downloads nacheinander, der Handshake nur am Anfang.
- **Neustart durch iOS:** Beendet iOS die App im Hintergrund, startet iOS sie bei einem Bluetooth-Ereignis wieder (Core-Bluetooth-Wiederherstellung). Ist dann noch eine Verbindung von vorher da, baut die App sie bewusst neu auf, damit der Handshake nicht zweimal auf einer Verbindung läuft.
- **Erst speichern, dann quittieren:** Das gilt im Hintergrund genauso. Der Datenordner ist ab dem ersten Entsperren nach dem Einschalten beschreibbar (`completeUntilFirstUserAuthentication`), also auch bei gesperrtem iPhone.
- **Messprotokoll:** Jeder Download trägt seinen Anlass. Pro Verbindung behält der Bericht die letzten 50 Downloads und zählt alle (`downloadsTotal`, `recordsTotal`).
- **„Trennen“** schaltet den automatischen Sync aus, sonst würde die App sofort wieder verbinden.

## Grenzen

- **Nicht wegwischen.** Wischt man die App im App-Umschalter weg, weckt iOS sie nicht mehr, bis man sie wieder öffnet.
- **Das Armband schickt auch in Ruhe von selbst Pakete** (Test vom 09.12.2026). Dadurch wird die App laufend geweckt, und der Anlass „Armband aktiv“ startet im Hintergrund einen Sync, sobald nach Ablauf der 15 Minuten (bis 0.4.0: 30 Minuten) das nächste Paket kommt. Tagsüber ist das praktisch sofort, nachts kommen die Pakete seltener, die Syncs liegen dann 17 bis 20 Minuten auseinander (Nachttest vom 10.12.2026). Die Hintergrund-Aktualisierung von iOS wird dafür nicht gebraucht.
- Nach einem Neustart des iPhones läuft erst wieder etwas, wenn das iPhone einmal entsperrt wurde.

## Vorbereitung

- Version 0.4.1 oder neuer aus GitHub Actions mit iloader installieren, siehe [ios-installation.md](ios-installation.md). Die Daten bleiben erhalten.
- Armband tragen, Bluefy geschlossen lassen.

## Ablauf

1. **App öffnen.** Unter „Automatischer Sync“ muss der Schalter an sein. Die App verbindet sich von selbst und startet einen Sync mit Anlass „Verbindung“.
2. Warten, bis der Sync fertig ist. Unter „Letzter Sync“ steht dann „jetzt“, darunter erscheint der Sync in der Liste.
3. **App in den Hintergrund schicken** (nicht wegwischen) und das iPhone sperren. Ein paar Stunden normal weitermachen.
4. **App öffnen** und die Liste ansehen: Wann gab es Syncs, mit welchem Anlass, wie viele Datensätze?
5. **Reichweite:** Mit dem iPhone für mindestens 10 Minuten in einen anderen Raum oder weiter weg gehen, dann zurückkommen, ohne die App zu öffnen. Später in der Liste nachsehen, ob ein Sync mit Anlass „Verbindung“ kam.
6. **Bluetooth** im Kontrollzentrum aus- und wieder einschalten. Die App muss sich ohne Tippen wieder verbinden.
7. **Über Nacht:** iPhone gesperrt liegen lassen. Am Morgen die Liste ansehen.
8. **Messprotokoll kopieren** und weitergeben.

## Vorlage für die Ergebnisse

| Frage | Ergebnis |
|---|---|
| Datum, App-Build (Version, Build, Commit), iOS-Version | |
| Automatisch verbunden nach dem Öffnen? | |
| Syncs im Hintergrund: wie viele, in welchen Abständen, welche Anlässe? | |
| Kam „Armband aktiv“ vor? Wie oft? | |
| Kam „Hintergrund“ vor? Wie oft? | |
| Nach Rückkehr in Reichweite: Sync mit „Verbindung“? Nach wie langer Zeit? | |
| Bluetooth aus und an: wieder verbunden? | |
| Über Nacht: Syncs, Lücken? | |
| Dauer eines Syncs nach 30–60 min Tragen | |
| Akku von iPhone und Armband auffällig? | |

## Zwischenergebnis vom 09.12.2026 (Version 0.4.0, Build 4, `4eaf044`)

WHOOP 4.0 (`WHOOP 4C2529814`), iOS 27.2, installiert mit iloader. Ausgewertet sind die Liste der Syncs von 19:39 bis 22:25 und das Messprotokoll der Verbindung ab 20:46. Uhrzeiten in Ortszeit.

| Frage | Ergebnis |
|---|---|
| Automatisch verbunden nach dem Öffnen? | ja, Sync mit „Verbindung“ um 19:39 (4.408 Datensätze in 1 min) |
| Syncs im Hintergrund: wie viele, in welchen Abständen, welche Anlässe? | 10 Syncs in 2 h 46 min. „Armband aktiv“ um 20:16, 21:23 und 22:00, dazwischen „App geöffnet“ und einmal „Verbindung“. Alle endeten mit „fertig, alle Blöcke gespeichert und quittiert“. |
| Kam „Armband aktiv“ vor? Wie oft? | ja, 3-mal, **jeweils genau 30 Minuten nach dem letzten Sync**. Laut Protokoll 2 bzw. 4 Sekunden nach Ablauf der 30 Minuten. Das Armband schickt also auch in Ruhe laufend Pakete. |
| Kam „Hintergrund“ vor? Wie oft? | nein. Wird bisher nicht gebraucht. |
| Nach Rückkehr in Reichweite: Sync mit „Verbindung“? Nach wie langer Zeit? | noch offen |
| Bluetooth aus und an: wieder verbunden? | **ja.** Ohne Tippen neu verbunden, Sync mit „Verbindung“ um 20:46 (1.888 Datensätze, 31 s). Geöffnet wurde die App erst um 20:53. Auf der neuen Verbindung lief der Handshake genau einmal. |
| Über Nacht: Syncs, Lücken? | noch offen |
| Dauer eines Syncs nach 30–60 min Tragen | 30 Minuten Tragen ≈ 1.900 bis 2.000 Datensätze in 42 Blöcken, **≈ 30 s Sync**. Nach 6 bis 7 Minuten ≈ 400 Datensätze in 5 bis 7 s. |
| Akku von iPhone und Armband auffällig? | Armband 86 % um 20:46. iPhone hing am Ladegerät, daher nicht beurteilbar. |

Messprotokoll der Verbindung ab 20:46:

| Kennzahl | Wert |
|---|---|
| Downloads | 7 auf einer Verbindung, ein Handshake, alle `fertig`, Uhr des Armbands `ok` |
| Datensätze | 8.239. Zwischen den Downloads lückenlos: Jeder beginnt in derselben oder der nächsten Sekunde, in der der vorige endete. |
| Datensicherheit | 0 CRC-Fehler, 0 verworfene Bytes bei 9.054 Daten-Frames. 9.260 Pakete gespeichert, 0 offen. |
| Durchsatz | 6,7 bis 8,4 KB/s, Quittung ≈ 120 ms pro Block wie in Schritt 3 |
| Hochrechnung | 19 bis 24 min Sync pro Tag (Schritt 3: 22 min), ≈ 9 MB pro Tag |

**Bewertung: trägt bisher.** Die offene Frage aus dem Plan ist beantwortet: Das Armband weckt die App von selbst, ein weiterer Anlass ist nicht nötig. Über den Tag verteilt kostet der Sync etwa 30 Sekunden alle 30 Minuten. Fertig ist Schritt 4 erst nach dem Test über Nacht und dem Reichweitentest.

**Änderung danach (0.4.1):** Der Abstand im Hintergrund ist auf Wunsch von 30 auf 15 Minuten gesenkt, damit die Daten frischer sind. Die Menge pro Tag bleibt gleich, sie verteilt sich nur auf doppelt so viele, halb so lange Syncs (≈ 1.000 Datensätze in ≈ 15 s). Die Tests über Nacht und zur Reichweite laufen mit 0.4.1.

## Nachttest vom 09./10.12.2026 (Version 0.4.1, Build 5, `e67a37f`)

Ausgewertet sind die Liste der Syncs und das Messprotokoll der Verbindung ab 23:49. Uhrzeiten in Ortszeit. Das iPhone hing nachts nicht am Ladegerät.

| Frage | Ergebnis |
|---|---|
| Automatisch verbunden nach dem Öffnen? | ja, Sync mit „Verbindung“ um 23:49 nach der Installation von 0.4.1 (2.524 Datensätze in 34 s) |
| Syncs im Hintergrund: wie viele, in welchen Abständen, welche Anlässe? | Bis 00:47 noch dreimal „App geöffnet“ und einmal „Armband aktiv“. Danach **25 Syncs von 01:07 bis 08:39, alle „Armband aktiv“**, ohne dass die App geöffnet wurde. Alle endeten mit „fertig“. |
| Kam „Armband aktiv“ vor? Wie oft? | ja, 26-mal. Abstand **16:39 bis 20:07 Minuten, im Mittel 18:50**, nicht 15. Ausgelöst wird erst beim nächsten Paket nach Ablauf der 15 Minuten. Nachts schickt das Armband offenbar seltener etwas: 113 Event-Frames in gut 9 Stunden, also etwa eines alle 5 Minuten. Am Abend vorher lösten die 30 Minuten noch auf die Sekunde genau aus. |
| Kam „Hintergrund“ vor? Wie oft? | nein |
| Nach Rückkehr in Reichweite: Sync mit „Verbindung“? Nach wie langer Zeit? | nicht getestet, zurückgestellt (siehe unten) |
| Bluetooth aus und an: wieder verbunden? | bestanden am 09.12. (siehe oben) |
| Über Nacht: Syncs, Lücken? | **Eine Verbindung die ganze Nacht**, von 23:49 bis mindestens 08:59, ein Handshake. Zwischen den Downloads lückenlos bis auf zwei Stellen, an denen das Armband selbst nichts aufgezeichnet hat: 38 s um 05:48 (fehlen auch im folgenden Download, vermutlich eine kurze Aufzeichnungspause im Schlaf) und etwa 08:22 bis 08:34 (Armband abgelegt). |
| Dauer eines Syncs nach 15–20 min Tragen | 1.080 bis 1.300 Datensätze in 22 bis 27 Blöcken, **14 bis 19 s Sync** |
| Akku von iPhone und Armband auffällig? | Armband 84 % um 23:49 (86 % am Vorabend um 20:46). Einen Wert vom Morgen gibt es nicht, die App liest den Akku nur beim Verbinden. iPhone ohne Ladegerät um 08:43 bei 94 %, der Stand vom Abend ist nicht notiert. Auffällig war nichts. |

Messprotokoll der Verbindung ab 23:49:

| Kennzahl | Wert |
|---|---|
| Downloads | 31 auf einer Verbindung, ein Handshake, alle `fertig`, Uhr des Armbands `ok` |
| Datensätze | 37.138, davon 29.647 in den 25 Syncs der Nacht |
| Datensicherheit | 0 CRC-Fehler, 0 verworfene Bytes bei 40.740 Daten-Frames. 41.667 Pakete (4,1 MB) gespeichert, 0 offen. |
| Durchsatz | 6,9 bis 8,6 KB/s, Quittung im Mittel 112 bis 128 ms pro Block |
| Hochrechnung | 18 bis 21 min Sync pro Tag, ≈ 9,3 MB pro Tag |

**Bewertung: Nachttest bestanden.** Die Verbindung hält über 9 Stunden bei gesperrtem iPhone, die App synchronisiert ohne Zutun etwa alle 19 Minuten und verliert dabei nichts. Dass es nachts nicht genau 15 Minuten sind, ist unkritisch: Die Daten bleiben bis zum nächsten Sync auf dem Armband.

## Ergebnis

**Schritt 4 ist am 10.12.2026 abgeschlossen** (Version 0.4.1). Das Armband weckt die App von selbst, ein weiterer Anlass ist nicht nötig. Die Hintergrund-Aktualisierung von iOS wird nicht gebraucht.

Der **Reichweitentest ist bewusst zurückgestellt** und wird bei Bedarf nachgeholt (Ablauf Punkt 5). Der Mechanismus dahinter, der Verbindungsauftrag ohne Zeitlimit, hat beim Test mit Bluetooth aus und an schon ohne Tippen neu verbunden.

## Danach

- Oberfläche nach den Mockups: als Gerüst gebaut in Version 0.5.0, siehe [oberflaeche.md](oberflaeche.md)
- Schritt 3a: letzter Export aus Bluefy, danach die Web-App entfernen
