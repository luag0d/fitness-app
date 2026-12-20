# Phase 1: Verbindungstest

Die Web-App ist seit Version 0.7.0 entfernt, ihr Code liegt in der Git-Historie.

Ziel: klären, ob der Weg über Web Bluetooth in Bluefy trägt. Erst danach steckt Arbeit in Auswertung und Oberfläche.

## Vorbereitung

- Seite ist auf GitHub Pages veröffentlicht, siehe [deployment-checkliste.md](deployment-checkliste.md).
- WHOOP-App auf dem iPhone beenden, damit sie die Verbindung nicht blockiert.
- Armband tragen, Akku über 20 %.
- iPhone: Auto-Sperre für die Dauer des Tests auf „Nie“ stellen (Einstellungen → Anzeige & Helligkeit). Ob Bluefy den Bildschirm selbst wach halten kann, misst der Test.

## Ablauf

1. **Seite in Bluefy öffnen.** Steht oben eine Warnung, fehlt Web Bluetooth.
2. **Speicher:** „Dauerhaften Speicher anfordern“ tippen. Ergebnis notieren.
3. **Verbinden** tippen und das WHOOP im Auswahldialog von Web Bluetooth wählen. Dieser Dialog gehört immer dazu. Erwartet: Status „verbunden und gekoppelt“, Akku in Prozent, Handshake mit Antworten, **kein** zusätzlicher Kopplungsdialog von iOS.
   - Taucht das Armband nicht auf: notieren, ob überhaupt ein Gerät erscheint.
4. **Probe starten.** Erwartet: „Block 1: Ende“, der Download endet mit `probe-fertig`. Die Probe liest nur den ersten Block. Enthält der nur Firmware-Logs, bleibt sie bei 0 Datensätzen, das ist kein Fehler.
   - Steht bei „Uhrzeit Armband“ „veraltet“: Test hier beenden und das Messprotokoll schicken.
5. **Export erstellen**, dann **Datei teilen** → „In Dateien sichern“ → „Auf meinem iPhone“. In der Dateien-App nachsehen, ob die Datei da ist.
6. Haken bei „Export liegt in der Dateien-App“ setzen.
7. **Voll-Download starten** und bestätigen. App offen und Display an lassen, bis der Download mit `fertig` endet. Bei Problemen „Abbrechen“.
8. **Messprotokoll kopieren** und weitergeben.

## Vorlage für die Ergebnisse

| Frage | Ergebnis |
|---|---|
| Datum, Bluefy-Version, iOS-Version | |
| Armband im Auswahldialog sichtbar? Name? | |
| Koppeln ohne zusätzlichen iOS-Dialog geklappt? | |
| Akku (Protokoll / Standard) | |
| Handshake: wie viele Antworten? | |
| Probe: Datensätze, Dauer, Übertragen | |
| Uhrzeit des Armbands plausibel? | |
| Dauerhafter Speicher gewährt? | |
| Export: Größe, Kontrolle vollständig, in Dateien-App gelandet? | |
| Wake Lock verfügbar? | |
| Voll-Download: Blöcke, Datensätze, Daten von–bis | |
| Voll-Download: Dauer, Durchsatz | |
| Hochrechnung: Sync-Dauer und Größe pro Tag | |
| Abbrüche, Fehler, Auffälligkeiten | |

## Entscheidung nach dem Test

- **Trägt:** Koppeln, Probe und Voll-Download klappen, ein Tag Daten dauert nur wenige Minuten. Weiter mit Phase 2 (Sync).
- **Trägt mit Einschränkung:** klappt, aber der Sync dauert zu lang. Dann den schnelleren Übertragungsmodus prüfen.
- **Trägt nicht:** Koppeln oder Download klappt in Bluefy nicht. Dann die Notlösungen aus dem Projektplan prüfen.

## Ergebnis vom 06.12.2026 (Version 0.1.0)

WHOOP 4.0 (`WHOOP <Seriennummer>`), Bluefy 3.9.3, iOS 18.7. Das Armband kam kurz vorher vom Ladegerät, die WHOOP-App war geschlossen und ist inzwischen deinstalliert.

| Frage | Ergebnis |
|---|---|
| Armband im Auswahldialog sichtbar? | ja, als `WHOOP <Seriennummer>` |
| Koppeln | klappt ohne zusätzlichen iOS-Dialog. Schreibzugriff nach 0,7 s bestätigt, bereit nach 8,3 s. |
| Akku | Protokoll 99,7 % (stimmt, frisch geladen). Standard-Kanal 10 %, also unzuverlässig. |
| Handshake | 5 von 6 Antworten. Nur SET_CLOCK antwortet nicht, das ist unkritisch. |
| Probe | 3 × je 1 Block mit 52 Firmware-Logs, 0 Datensätze, 3,8 KB in 0,6 s. Immer derselbe Block (Trim 9762): Abbrechen löscht nichts. |
| Uhrzeit des Armbands | plausibel |
| Dauerhafter Speicher | abgelehnt, obwohl Bluefy die API anbietet |
| Export | erstellt und heruntergeladen |
| Wake Lock | aktiv |
| Voll-Download | 3 Läufe, 52 Blöcke, alle gespeichert und quittiert, 1109 Datensätze im Format Version 24, jeweils sauber mit `fertig` beendet |
| Durchsatz | 7,1 bis 7,5 KB/s, rund 65 Datensätze pro Sekunde, 114 B pro Datensatz |
| Hochrechnung | **ein Tag ≈ 21–23 min Sync und ≈ 10 MB**. Der erste Sync mit 14 Tagen dauert ≈ 5 h. |
| Auffälligkeiten | Aus der Zeit am Ladegerät lagen keine Daten vor. Die ersten 21 Blöcke enthielten nur Firmware-Logs. |

**Entscheidung: trägt mit Einschränkung.** Koppeln, Handshake, Download, Speichern und Quittieren funktionieren in Bluefy zuverlässig. Für einen bequemen täglichen Sync ist der Durchsatz knapp. Version 0.2.0 misst deshalb pro Block, wie viel Zeit auf Übertragung, Speichern, Quittung und Lücken entfällt. Erst danach wird entschieden, ob sich die Übertragung beschleunigen lässt.

Die Hochrechnung von 0.1.0 (66 min pro Tag) war zu pessimistisch, weil sie die Blöcke nur mit Logs mitgezählt hat. Ab 0.2.0 rechnet die App nur mit den Datenblöcken.

### Nächster Test (Version 0.2.0)

Das Armband einen Tag tragen, dann einmal synchronisieren und das Messprotokoll schicken. Gesucht sind die Zeitanteile (Übertragung, Speichern, Quittung, Lücken) und die Hochrechnung auf Basis einer echten Datenmenge.
