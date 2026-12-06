# Phase 1: Verbindungstest

Ziel: klären, ob der Weg über Web Bluetooth in Bluefy trägt. Erst danach steckt Arbeit in Auswertung und Oberfläche.

## Vorbereitung

- Seite ist auf GitHub Pages veröffentlicht, siehe [deployment-checkliste.md](deployment-checkliste.md).
- WHOOP-App auf dem iPhone beenden, damit sie die Verbindung nicht blockiert.
- Armband tragen, Akku über 20 %.
- iPhone: Auto-Sperre für die Dauer des Tests auf „Nie“ stellen (Einstellungen → Anzeige & Helligkeit). Ob Bluefy den Bildschirm selbst wach halten kann, misst der Test.

## Ablauf

1. **Seite in Bluefy öffnen.** Steht oben eine Warnung, fehlt Web Bluetooth.
2. **Speicher:** „Dauerhaften Speicher anfordern“ tippen. Ergebnis notieren.
3. **Verbinden** tippen und das WHOOP im Auswahldialog wählen. Erwartet: Status „verbunden und gekoppelt“, Akku in Prozent, Handshake mit Antworten.
   - Taucht das Armband nicht auf: notieren, ob überhaupt ein Gerät erscheint.
4. **Probe starten.** Erwartet: „Erster Datensatz …“ im Protokoll, danach „Block 1: Ende“, Download endet mit `probe-fertig`. Uhrzeit des Armbands muss „plausibel“ sein.
   - Steht dort „veraltet“: Test hier beenden und das Messprotokoll schicken.
5. **Export erstellen**, dann **Datei teilen** → „In Dateien sichern“ → „Auf meinem iPhone“. In der Dateien-App nachsehen, ob die Datei da ist.
6. Haken bei „Export liegt in der Dateien-App“ setzen.
7. **Voll-Download starten** und bestätigen. App offen und Display an lassen, bis der Download mit `fertig` endet. Bei Problemen „Abbrechen“.
8. **Messprotokoll kopieren** und weitergeben.

## Vorlage für die Ergebnisse

| Frage | Ergebnis |
|---|---|
| Datum, Bluefy-Version, iOS-Version | |
| Armband im Auswahldialog sichtbar? Name? | |
| Koppeln ohne Dialog geklappt? | |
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
