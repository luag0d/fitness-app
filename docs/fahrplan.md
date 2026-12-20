# Fahrplan

**Stand:** 20.12.2026, Release 0.7.0 erschienen (Tag `v0.7.0` auf `main`), Etappe 2 in Arbeit.

Die Grundlage steht: Sync im Vorder- und Hintergrund (Schritte 3 und 4), Oberfläche mit allen Bildschirmen (0.5.0) und mit „Puls heute“ der erste echte Wert (0.6.0). Alle übrigen Karten zeigen Beispielwerte. Fast jede weitere Auswertung braucht Felder, die am eigenen Armband bestätigt sein müssen. Deshalb ist der Feld-Check das Tor zu allem Weiteren. Seit dem 19.12. ist er ausgewertet: Lage und RR-Intervalle tragen, der Hautkontakt nicht. Die Tragezeit kommt stattdessen aus den Lücken ([feldcheck.md](feldcheck.md)).

## Übersicht

| Etappe | Inhalt | Version | hängt ab von |
|---|---|---|---|
| 0 | 0.6.0 prüfen, Feld-Check, Branches zusammenführen | 0.6.0 | Prüfung auf dem iPhone |
| 1 | Grundlage aufräumen: Web-App entfernen, Speicherplatz, erstes Release | 0.7.0 | Etappe 0 |
| 2 | Tragezeit und Schlaf | 0.8.0 | Feld-Check: Lage (bestätigt), Tragezeit aus Lücken |
| 3 | Nachtwerte und Erholung | 0.9.0 | Etappe 2, Feld-Check: RR (plausibel) |
| 4 | Belastung und Bewegung | 0.10.0 | Etappe 2 |
| 5 | Aktivierung in Ruhe | 0.11.0 | Etappen 2 und 4 |
| 6 | Ohne Beispielwerte | 1.0.0 | Etappen 2 bis 5, Wunsch von Micha |

Jede Etappe läuft gleich ab: Plan, Umsetzung in kleinen Commits, Tests in BandKit, Code-Review, Build und Prüfung auf dem iPhone, dann Merge nach `develop`. Eine Etappe mit neuer Version endet mit einem Release (Security-Check, `CHANGELOG.md`, Tag).

## Etappe 0: 0.6.0 abschließen

- **Prüfung auf dem iPhone:** Build 6b3717a läuft, Datum und Zahlen erscheinen deutsch. Den Hintergrund-Sync über Nacht behält Micha im Blick (19.12.).
- **Feld-Check:** erledigt am 19.12. mit dem Export vom 10.12., Ergebnis in [feldcheck.md](feldcheck.md), [protokoll.md](protokoll.md) und [berechnungsgrundlagen.md](berechnungsgrundlagen.md), Abschnitt 2.
- **Uhrzeit des Armbands:** erledigt am 19.12. Nach leerem Akku verliert das Armband die Uhrzeit und zeichnet nichts auf, so vom 18.12. bis zum Abend des 19.12. Das alte SET_CLOCK mit 8 Bytes hat die Uhr nie gestellt, am 06.12. tat das ein anderes Gerät, vermutlich die offizielle WHOOP-App. Seit Build 6b3717a sendet die iOS-App bei jeder Verbindung die 9-Byte-Form aus poop und gowhoop (Entscheidung von Micha am 19.12.). Das Armband antwortet darauf und zeichnet wieder auf. Der Reboot bleibt gesperrt. Einzelheiten in [protokoll.md](protokoll.md#uhrzeit-des-armbands).
- **Daten auf dem iPhone:** Die App war zwischen dem 10. und 19.12. gelöscht. Auf dem iPhone liegen deshalb erst Daten ab dem 19.12., die vom 07. bis 10.12. nur im Export vom 10.12.
- `feature/ios-layout` und `feature/auswertung-puls` nach `develop` mergen. Beide sind geprüft (Code-Review mit behobenen Funden).
- Schlafziel 6 h und Bewegungsziel 50 min pro Woche sind bewusst so eingestellt (Micha, 19.12.).

**Ergebnis:** Klarheit, welche Felder tragen. Davon hängt ab, ob die Etappen 2 bis 5 wie geplant gehen oder ein Plan B nötig ist (siehe unten).

## Etappe 1: Grundlage aufräumen (0.7.0)

Der Plan, mit der neuen Oberfläche „Höhenluft“, steht in [etappe-1-grundlage-und-oberflaeche.md](etappe-1-grundlage-und-oberflaeche.md).

**Stand 20.12.:** umgesetzt sind das Entfernen der Web-App, die Oberfläche „Höhenluft“, die Größe der Datenbank und die Erinnerung an den Export. Der Build in GitHub Actions ist durchgelaufen, Micha hat auf dem iPhone geprüft. Das Release 0.7.0 ist am 20.12. erschienen, mit [CHANGELOG.md](../CHANGELOG.md) und Security-Check.

- **Schritt 3a:** erledigt am 20.12. Die Web-App ist mit Tests, Pages-Workflow und Doku entfernt, ihr Code liegt in der Git-Historie. Ein letzter Export aus Bluefy entfiel: Die Daten dort waren nicht wichtig, und Bluefy ist gelöscht (Micha, 19.12.). Die alte Seite auf GitHub Pages schaltet Micha in den Einstellungen des Repos ab.
- **Speicherplatz:** Die Originalpakete wachsen um rund 9 MB pro Tag, also gut 3 GB im Jahr. Sie liegen nur auf dem iPhone und sind von Backups ausgenommen, gesichert wird nur über den Export. Dazu gehören:
  - Größe in MB: steht jetzt im Blatt „Daten und Export“, neben der Zahl der Pakete.
  - Hinweis, wann der letzte Export war.
  - **Entscheidung nötig:** ob alte Originalpakete nach einem geprüften Export je gelöscht werden dürfen. Bisher gilt, dass sie unverändert bleiben, damit sich alles neu berechnen lässt.
- **Erstes Release:** Branch `main` anlegen, `CHANGELOG.md` beginnen, Security-Check über alles seit Beginn, `release/0.7.0`, Tag `v0.7.0`.

## Etappe 2: Tragezeit und Schlaf (0.8.0)

Der Plan steht in [etappe-2-tragezeit-und-schlaf.md](etappe-2-tragezeit-und-schlaf.md).

Braucht die Lage aus dem Feld-Check (bestätigt). Der Hautkontakt trägt nicht, die Tragezeit kommt aus den Lücken (Plan B unten).

- Lage aus den Datensätzen lesen, ableiten wie den Puls je Sekunde (eigene Tabellen, neu berechenbar).
- Tragezeit aus den Lücken erkennen: Abgelegt und am Ladegerät zeichnet das Armband nichts auf. Ungültige Abschnitte ausschließen.
- Bewegungslose Fenster (Abschnitt 3.3).
- Schlaf erkennen nach Abschnitt 4.2 (Armwinkel nach van Hees, dann die zweite Regel), Schlaffenster, Dauer, Wachzeit, Aufwachphasen, Effizienz (4.1).
- Schlaf-Bildschirm echt, Kachel Schlaf auf Heute, Schlafdauer im Verlauf, Regelmäßigkeit über sieben Nächte (4.6).
- Vorher an eigenen Nächten prüfen, ob die erkannten Zeiten zum eigenen Gefühl passen (Abschnitt 4.2 verlangt das ausdrücklich).

## Etappe 3: Nachtwerte und Erholung (0.9.0)

Braucht das Schlaffenster aus Etappe 2 und die RR-Intervalle aus dem Feld-Check.

- RR-Intervalle bereinigen (3.1), RMSSD je 5-Minuten-Fenster im Schlaf (3.2, 6.1).
- Ruhepuls der Nacht, Atemfrequenz im Schlaf (8.1).
- Eigene Baseline über 28 Tage mit Anlaufzeit (3.4): Ruhepuls nach 7 Nächten, HRV ab 14 Nächten vorläufig.
- Erholung in drei Stufen (6.4), Kacheln HRV und Ruhepuls mit Normalbereich, Verlauf für HRV, Ruhepuls und Atmung.
- Die Daten auf dem iPhone reichen bei Erscheinen schon für eine Baseline, denn das Armband zeichnet seit dem Abend des 19.12. wieder auf. Ältere Nächte liegen nur in den Exporten.

## Etappe 4: Belastung und Bewegung (0.10.0)

Braucht Bewegung aus der Lage und den Ruhepuls aus Etappe 3.

- Ruhepuls im Wachen aus bewegungslosen Fenstern, bis dahin der Ruhepuls der Nacht (5.1).
- Maximalpuls aus eigenen Höchstwerten als Minutenmedian, wenn er mehrfach erreicht wurde (5.1).
- Bewegungsminuten pro Woche ab 40 % der Pulsreserve, intensive doppelt, nur bei Bewegung des Armbands (5.2). Karte „Bewegung diese Woche“ echt.
- Tagesbelastung als TRIMP (5.3), Summe über 7 und 28 Tage im Verlauf, Kachel Belastung.
- **Empfehlung für den Tag** (5.6, Wunsch von Micha am 20.12.2026, mit Zahl):
  - Richtung aus der Erholung: leicht oder Pause, normal, intensiv möglich.
  - Pulsbereich in Schlägen pro Minute aus den Zonen.
  - Rahmen für die Tagesbelastung aus den eigenen Trainingstagen der letzten 4 Wochen, höchstens 10 % über dem höchsten Tag. Nach weniger als 6 h Schlaf eine Stufe tiefer, bei HRV unter oder über dem Normalbereich leicht oder Pause.
  - „Heute noch offen“: Rahmen minus bisherige Belastung.
  - Eigener Plan vor der Umsetzung. Braucht echte Werte aus Etappe 3 (HRV, Ruhepuls) und der Tagesbelastung.

## Etappe 5: Aktivierung in Ruhe (0.11.0)

- Verfahren nach Abschnitt 7.3: Puls in bewegungslosen Fenstern gegen die eigene Baseline je Tagesstunde, Abschnitte von 30 Minuten.
- Karte „Aktivierung in Ruhe“ echt, wieder mit der Pille „vorläufig“.
- Braucht 28 Tage Daten für die Baseline je Stunde, das ist bei Erscheinen vorhanden.

## Etappe 6: ohne Beispielwerte (1.0.0)

- Keine Karte braucht mehr Beispielwerte, `SampleData.swift` und die Hinweise fallen weg.
- Version 1.0.0 nur auf ausdrücklichen Wunsch von Micha. Sonst geht es mit Minor-Versionen weiter.

## Später, ohne festen Platz

- Kalorien (8.2, schwach belegt). Das Profil ist vorbereitet.
- Puls-Erholung nach Belastung als eigener Verlauf (8.3).
- Schlafphasen (4.7, schwach belegt).
- SpO2 und Hauttemperatur (8.4), erst wenn der Feld-Check die Rohwerte deuten kann.
- Knopf „Neu berechnen“ für die abgeleiteten Daten, sobald eine Rechnung sich ändert.
- Reichweitentest aus Schritt 4, zurückgestellt zugunsten der Auswertungen (Micha, 19.12.).

## Plan B, falls der Feld-Check Felder nicht bestätigt

- **Lage nicht lesbar:** Schlaf, bewegungslose Fenster, Bewegungsminuten und Aktivierung hängen daran. Dann zuerst gezielt weiter suchen, etwa mit Mitschnitten bei bekannter Haltung (liegen, Arm still, gehen). Ein Schlaf nur aus dem Puls wäre deutlich ungenauer und müsste neu geplant werden.
- **Hautkontakt nicht lesbar:** Tragezeit aus Puls 0 und Lücken schätzen. Seit dem Feld-Check vom 19.12. der Fall. Die Lücken reichen, weil das Armband abgelegt nichts aufzeichnet.
- **RR-Intervalle unbrauchbar:** keine HRV und keine Atemfrequenz. Erholung dann nur aus dem Ruhepuls, mit Hinweis.
