# Schritt 4: Sync im Hintergrund (native App, ab 0.4.0)

Ziel: Die App bleibt von selbst mit dem Armband verbunden und lädt die Daten im Hintergrund in kleinen Stücken, auch wenn das iPhone gesperrt ist. Niemand muss mehr „Verbinden“ oder „Voll-Download“ tippen.

Grundlage ist der Test von Schritt 3 (siehe [schritt-3-sync-vordergrund.md](schritt-3-sync-vordergrund.md)): Ein Tag Daten braucht rund 22 Minuten Übertragung. Am Stück ist das unpraktisch, verteilt auf den Tag geht es nebenbei.

## Wie iOS die App im Hintergrund laufen lässt

iOS gibt einer App im Hintergrund keine Zeitgeber. Sie wird nur kurz geweckt, wenn etwas passiert. Solange ein Download läuft, kommen laufend Pakete, und die App bleibt wach. Die App nutzt deshalb jedes Wecken als **Anlass**. Ob ein Voll-Download startet, entscheidet `AutoSyncPolicy` in `ios/Packages/BandKit/Sources/BandKit/AutoSync.swift`:

| Anlass | Bedeutung | Sync, wenn der letzte vollständige Sync älter ist als |
|---|---|---|
| Verbindung (`connected`) | neue Verbindung steht, Handshake fertig | immer |
| App geöffnet (`foreground`) | App kommt in den Vordergrund | 5 min |
| Armband aktiv (`bandActivity`) | Paket vom Armband außerhalb eines Downloads, höchstens einmal pro Minute gemeldet | 30 min |
| Hintergrund (`backgroundRefresh`) | Hintergrund-Aktualisierung von iOS, Zeitpunkt bestimmt iOS | 30 min |
| von Hand (`manual`) | Knopf „Voll-Download starten“ | immer |

Ein gescheiterter Versuch wird frühestens nach 5 Minuten wiederholt. Als „vollständig“ zählt ein Voll-Download, der mit „fertig“ oder „Leerlauf“ endet.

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
- **Ob das Armband im Ruhezustand von selbst Pakete schickt, ist noch unbekannt.** Schickt es nichts, synchronisiert die App im Hintergrund nur nach einer neuen Verbindung, bei der Hintergrund-Aktualisierung von iOS und beim Öffnen der App. Genau das soll der Test zeigen.
- Nach einem Neustart des iPhones läuft erst wieder etwas, wenn das iPhone einmal entsperrt wurde.

## Vorbereitung

- Version 0.4.0 aus GitHub Actions mit iloader installieren, siehe [ios-installation.md](ios-installation.md). Die Daten bleiben erhalten.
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

## Danach

Je nachdem, wie oft iOS die App im Ruhezustand weckt, ist der Sync im Hintergrund fertig. Sonst kommt ein weiterer Anlass dazu.
