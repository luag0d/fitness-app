# Offene Funde

Funde aus Reviews und Prüfungen, die nicht sofort behoben wurden. Ist ein Fund behoben, wird er hier gestrichen. Die Behebung steht dann in der Commit-Message.

## Security-Check vor 0.7.0: App

**Gefunden:** 20.12.2026 im Security-Check vor dem ersten Release. Keiner der Funde ist hoch. Alle ändern die App und kommen deshalb erst nach dem Release, damit 0.7.0 genau der auf dem iPhone geprüfte Build bleibt.

- **Zwischenablage:** „Messprotokoll kopieren“ legt den Bericht mit Gerätename, Akku und Puls des ersten Datensatzes in die allgemeine Zwischenablage. Universal Clipboard gibt ihn an andere Apple-Geräte weiter, andere Apps können ihn ohne Ablaufzeit lesen (`AppModel.swift`). Vorschlag: nur lokal und mit Ablaufzeit, über `UIPasteboard.general.setItems(…, options: [.localOnly: true, .expirationDate: …])`.
- **Exportdatei:** Der Export liegt in `tmp/Export/` in der Standard-Schutzklasse und bleibt dort bis zum nächsten Export. Vorschlag: Schutzklasse „vollständig, außer wenn offen“ und den Ordner beim Start der App und beim Verlassen von „Daten und Export“ leeren.
- **Dauerhaft speichern:** Auf Apple-Plattformen leert `synchronous=FULL` den Cache des Speichers nicht, das tut erst `PRAGMA fullfsync`. Bei echtem Stromverlust wäre ein quittierter Block nicht sicher gespeichert. Das Ergebnis von `journal_mode=WAL` wird außerdem nicht geprüft (`SQLiteStore.swift`). Vorschlag: `fullfsync` und `checkpoint_fullfsync` einschalten und `wal` prüfen.
- **Auswahl des Armbands:** In der Suche erscheint jedes Gerät, dessen Name mit „WHOOP“ beginnt. Ein fremdes Gerät könnte nach der Wahl Datensätze einspeisen oder die Datenbank füllen, Befehle aber nicht einschleusen (`Transport.swift`, `SyncSession.swift`). Vorschlag: nur die Dienst-UUID oder `WHOOP` plus 9 Zeichen zulassen und Pakete außerhalb eines Downloads je Verbindung begrenzen.
- **Einlesen von Exporten:** Ohne Grenze für die Zeilenlänge wächst der Aufwand bei einer Zeile ohne Umbruch quadratisch: 32 MB brauchen 5 s (`Exporter.swift`). Betroffen sind nur die Werkzeuge am PC und die Kontrolle der eigenen, gerade erzeugten Datei. Vorschlag: nur im neu gelesenen Teil nach dem Umbruch suchen, Zeilen über 1 MB als Fehler werten und beim ersten Fehler abbrechen.

## Security-Check vor 0.7.0: Werkzeuge

**Gefunden:** 20.12.2026 im Security-Check vor dem ersten Release.

`scripts/swift.Dockerfile` bindet das Swift-Image per Tag ein, nicht per Digest, und `libsqlite3-dev` ohne feste Version. Der Container läuft ohne Netz, hat aber das Repo beschreibbar eingebunden. Den Digest konnte ich ohne Anmeldedaten für Docker nicht abfragen.

Vorschlag: `FROM swift:6.3.3-noble@sha256:…` mit dem Digest, den `docker buildx imagetools inspect swift:6.3.3-noble` zeigt.

## Feld-Check mischt Formatversionen

**Gefunden:** 19.12.2026 beim ersten Lauf.

`fieldcheck` rechnet die Abschnitte 3, 4 und 6 über alle Datensätze. Version 25 trägt an Offset 21 und 22 aber keinen Puls und keine RR-Anzahl. Dadurch weist die Puls-Verteilung Werte von 1 bis 29 und 255 aus, die in Version 24 nicht vorkommen, und die RR-Anzahl je Datensatz ist verfälscht.

Beim Gegencheck der Berechnungsgrundlagen am 20.12.2026 kam dazu: Auch Abschnitt 5 (Lage), Abschnitt 7 (Bytekarte) und die Stichprobe nehmen Datensätze der Version 25 auf. Deren Wert an Offset 21 liegt bei 1 bis 29 und zählt deshalb als „Puls > 0“. Wegen der robusten Streuung wirkt sich das wohl wenig aus.

Vorschlag: Die Abschnitte 3 bis 7 und die Stichprobe rechnen nur mit Version 24, die übrigen Versionen werden im Überblick getrennt gezählt.

## Feld-Check meldet eine längste Lücke, wenn es keine gibt

**Gefunden:** 19.12.2026 beim Lauf mit dem Export der früheren Web-App.

Gibt es keine Lücke über 5 s, steht in Abschnitt 2 „längste: 0.0 min ab 01.01. 01:00“. Gemeint ist der Unix-Zeitpunkt 0.

Vorschlag: Die Angabe zur längsten Lücke nur ausgeben, wenn es eine gibt.

## Schwelle des Schlaffensters begrenzen

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

GGIR und die Laborprüfung von van Hees 2018 begrenzen die Schwelle für ruhige Abschnitte auf 0,13 bis 0,50° (berechnungsgrundlagen.md, 4.2). Die Grenzen stammen von Geräten mit 85 bis 100 Messungen pro Sekunde, das Armband liefert die Lage etwa einmal pro Sekunde. Ohne Untergrenze kann eine Schwelle von 0 jedes Fenster verhindern.

Vorschlag: Die Schwelle ohne und mit Begrenzung mitschreiben und an eigenen Nächten zählen, wie oft die Grenzen greifen. Erst dann entscheiden. Bis dahin mindestens die Untergrenze 0,13° anwenden.

**Stand 20.12.2026:** So umgesetzt. Die App schreibt die Schwelle roh, begrenzt und angewandt mit und wendet nur die Untergrenze an. Dabei fiel auf: Ohne Obergrenze wächst die Schwelle an einem durchweg unruhigen Tag mit, dann entsteht trotzdem ein Fenster. Der Schlaf-Check zählt, wie oft die Grenzen greifen.

**Review vom 20.12.2026:** Tage ganz ohne Schlafabschnitt ergeben inzwischen keine Nacht mehr. Offen bleibt ein Folgefall: Schläft Micha bis nach 12 Uhr und trägt das Armband in der nächsten Nacht nicht, kann das Fenster des nächsten Morgens am Mittag davor liegen und Schlaf enthalten, der schon zur Nacht davor zählt. Die Obergrenze 0,50° würde das verhindern.

## Lage des Armbands kalibrieren

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Das Verfahren von van Hees setzt kalibrierte Beschleunigungsdaten voraus, GGIR kalibriert vor der Rechnung. Ob die Lagewerte des Armbands kalibriert sind, ist unbekannt.

Vorschlag: Im Feld-Check prüfen, wie stark der Betrag der Lage in Ruhe zwischen Tagen und Tragepositionen schwankt. Schwankt er spürbar, eine Kalibrierung wie in GGIR vorsehen.

**Stand 20.12.2026:** Der Schlaf-Check gibt je Nacht Median und Streuung des Betrags in den Schlafabschnitten aus.

## Beispielwert der Streuung der Einschlafzeit

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Entschieden am 20.12.2026: Die App zeigt die Streuung im eigenen Verlauf ohne die Stufen nach Huang, als Standardabweichung der Stichprobe über die letzten 7 Nächte (4.6, `SleepRegularity`). Offen ist nur noch der Beispielwert: `SampleData.onsetSpreadMinutes` nennt 34 min, die gezeigten Einschlafzeiten ergeben 37,5 bzw. 40,5 min.

Vorschlag: Fällt weg, sobald die Seite Nacht echte Werte zeigt (Etappe 2, Teil E).

## RR-Intervalle entfernen oder korrigieren

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Lipponen & Tarvainen korrigieren auffällige Intervalle, die App entfernt sie und bildet über die Lücke keine Differenz (3.1). Das stützt Morelli 2019 für RMSSD, Leitlinien bevorzugen für die HRV aber Interpolation.

Vorschlag: Beide Varianten an eigenen Nächten rechnen und vergleichen, bevor die Regel im Code festgeschrieben wird.

## Lücken in der RR-Folge und die 5-%-Grenze

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Die 5-%-Grenze zählt auffällige Schläge (3.1). Eine Lücke in der RR-Folge, bei der die Summe der Intervalle kleiner ist als die verstrichene Zeit, zählt bisher nicht mit. Ein Fenster mit großer Lücke kann so als gültig durchgehen.

Vorschlag: Eine Lücke wie ein entferntes Intervall behandeln, also keine Differenz darüber bilden und sie in die 5-%-Grenze zählen. Alternativ eine Mindestabdeckung je Nachtfenster wie bei den Tagesfenstern. Den Anteil verworfener Fenster je Nacht speichern.

## Mindestzahl gültiger Nächte für den HRV-Wochenwert

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Mindestens 3 gültige Nächte pro Woche gelten nach Plews 2014 für trainierte Sportler, bei Freizeitsportlern nennen die Autoren etwa 5 (6.2). Die Streuung von lnRMSSD innerhalb der Woche ist mit wenigen Nächten kaum aussagekräftig.

Vorschlag: Das 7-Nächte-Mittel erst ab 5 gültigen Nächten werten und mit 3 bis 4 Nächten als vorläufig zeigen. Die Streuung innerhalb der Woche nur ab 5 gültigen Nächten zeigen.

## Bezug des HRV-Normalbereichs

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Der gleitende Bezug über 28 Tage schließt die 7 Nächte des aktuellen Werts ein. Ein über Wochen sinkender Wert zieht den Bezug mit, und Nächte unter Stress oder Krankheit landen darin (6.2). Die Trainingsstudien nutzten einen festen Bezug, Vesterinen 2016 fordert, ihn nicht unter starkem Stress oder Krankheit zu erheben.

Vorschlag: Den Bezug aus den Nächten 8 bis 35 vor dem aktuellen Tag rechnen, wie bei der Atemfrequenz, oder eine Langzeitgrenze ergänzen. Nächte mit auffälligem Ruhepuls (6.3) aus dem Bezug nehmen. Beides an eigenen Daten prüfen.

## Kombination von HRV und Ruhepuls in drei Stufen

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Die Tabelle in 6.4 nutzt für „Über Normal“ die Bedingung „Ruhepuls nicht erhöht“. Diesen Begriff definiert 6.3 nicht, dort gibt es nur „Hinweis“ und „Auffällig“. Der Fall „HRV über dem Normalbereich und Ruhepuls auf Hinweis“ ist damit keiner Stufe zugeordnet. Auch ein gemeinsames Sinken von HRV und Ruhepuls, das Buchheit 2014 bei guter Anpassung nicht als Warnzeichen deutet, landet bisher in „Unter Normal“.

Vorschlag: In 6.4 nur die Begriffe aus 6.3 verwenden und jede Kombination genau einer Stufe zuordnen, etwa „Normal mit Hinweis auf den Puls“ als eigene Festlegung. Festlegen, wie ein gemeinsames Sinken von HRV und Ruhepuls gezeigt wird (Buchheit 2014, Tabelle 2).

## NightSignal genau übernehmen oder Abweichung messen

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

NightSignal bildet das Nachtmittel aus Pulswerten ohne Schritte zwischen 0 und 7 Uhr, schneidet die Werte auf ganze Schläge ab und füllt einzelne fehlende Nächte auf (6.3). Die Schwellen von 3 und 4 Schlägen/min sind auf diese Größe abgestimmt. Die App nimmt den mittleren Puls im Schlaffenster. Die Stufe Hinweis ist nicht geprüft.

Vorschlag: Entscheiden, ob die App für diese Regel das Nachtmittel wie NightSignal bildet oder beim Schlaffenster bleibt. Im zweiten Fall an eigenen Nächten messen, wie weit beide Werte auseinanderliegen. Die Stufe Hinweis in der Oberfläche als ungeprüft kennzeichnen.

## Ruhepuls für die Zonen

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Die App nimmt für die Zonen den Ruhepuls im Wachen. Welcher Wert der richtige Bezug ist, ist strittig: Matsuura 2019 und die Empfehlung von INTERLIVE (Schumann 2025) sprechen für den Puls im Schlaf, die Prüfung von Warner 2025 lief mit dem Ruhepuls der Uhr (5.1). Ein späterer Wechsel verschiebt Bewegungsminuten und TRIMP.

Vorschlag: Die Wahl an eigenen Daten prüfen, sobald beide Werte vorliegen. Bei einem Wechsel Minuten und TRIMP der bisherigen Tage aus den Originaldaten neu rechnen, damit der eigene Schnitt keinen Sprung hat.

## Maximalpuls aus gemessenen Höchstwerten

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Gemessene Höchstwerte heben den Maximalpuls nur nach oben an (5.1). Ein veröffentlichtes Verfahren, ihn aus Alltagsdaten eines Armbands zu schätzen, gibt es nicht. Liegt der echte Maximalpuls unter der Formel, beginnt die moderate Zone zu spät. Das lässt sich nur mit einem von Hand eingetragenen Wert beheben.

Vorschlag: Den übernommenen Höchstwert mit Datum zeigen und verwerfen lassen. Optional eine Plausibilitätsgrenze als eigene Festlegung, etwa Formel + 20 Schläge/min. Werte vom Oberarm nur bevorzugen, wenn der Nutzer den Tragort angibt. In der Oberfläche beim Maximalpuls auf den Eintrag von Hand hinweisen.

## Atemfrequenz nach Natarajan umsetzen

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

8.1 beschreibt jetzt das Verfahren von Natarajan 2021 mit gemittelten Spektren, Rauschschwelle und gültigem Bereich. Offen sind zwei Festlegungen: Die App erkennt keine Schlafphasen, Natarajan ließ für die Verteilung den REM-Schlaf weg. Und Miller 2020 nahm für die Baseline nur Tage, vor denen alle 21 Nächte einen Wert hatten.

Vorschlag: Den ganzen Schlaf auswerten und die Einordnung gegen 11,8 bis 19,2 Atemzüge/min nur mit Vorbehalt zeigen. Für die Baseline eine Mindestzahl gültiger Nächte im Fenster von vor 21 bis vor 7 Tagen festlegen.

## Ausblenden nach Training

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Die App blendet nach einem Training 3,5 Stunden aus (7.3). Nach mittleren Läufen war der Puls bei Presby 2023 aber bis 4,5 Stunden erhöht. Untersucht wurden nur Läufe, eingeteilt mit einem nicht veröffentlichten Verfahren von WHOOP. Wann ein Training als mittel oder hart gilt, legt die Doku nicht fest.

Vorschlag: Mittel und hart über die Zeit in den Zonen aus 5.1 festlegen, als eigene Festlegung. Nach mittleren Einheiten 4,5 Stunden ausblenden oder die Dauer an eigenen Daten bestimmen.

## Kalorienformel nach Keytel

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Keytel 2005 wurde bei gleichmäßiger Belastung von 57 bis 90 % des Maximalpulses an 18- bis 45-Jährigen bestimmt (8.2). Die App will die Formel für alle Minuten ab der moderaten Zone nutzen, also auch über 90 %. Ob der Wert den Ruheumsatz enthält, ist nicht geklärt, Zweitquellen widersprechen sich. Die Koeffizienten sind nur aus Zweitquellen gelesen. Code dazu gibt es noch nicht.

Vorschlag: Vor der Umsetzung am Volltext klären, ob der Wert brutto ist. Über 90 % des Maximalpulses begrenzen oder kennzeichnen. Außerhalb von 18 bis 45 Jahren einen Hinweis zeigen.

## Name des Ruheumsatzes in BandKit

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Mifflin 1990 schätzt den Ruheumsatz, nicht den Grundumsatz im strengen Sinn (8.2). Seit 0.7.0 heißt der Wert in den Einstellungen „Ruheumsatz (nach Mifflin)“ und ist auf 10 kcal gerundet. In BandKit heißt die Funktion noch `basalMetabolicRate` (`Profile.swift`), ihr Kommentar spricht vom Grundumsatz.

Vorschlag: In `restingEnergyExpenditure` umbenennen, spätestens wenn Etappe 4 die Kalorien baut.

## Angenommene Werte im Profil

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Bis die App den Ruhepuls misst, nimmt sie für die angezeigte Grenze der moderaten Bewegung 60 Schläge/min an (8.5). Dafür gibt es keine Quelle. Im Wachen liegt der Ruhepuls meist höher, Peters 2021 maß sitzend im Mittel 67 bis 77 Schläge/min. Ohne Geburtsjahr beginnt der eigene Maximalpuls mit 180, dem Wert für 40 Jahre. Die Oberfläche sagt nicht, dass dieser Wert auf einem angenommenen Alter beruht.

Vorschlag: Den angenommenen Ruhepuls anheben, etwa auf 70, oder die Grenze erst zeigen, wenn die App den Ruhepuls gemessen hat. Beim Startwert 180 im UI dazuschreiben, dass er auf angenommenen 40 Jahren beruht.

## Altersbereich der Eingabe

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

Das Profil erlaubt 10 bis 100 Jahre (`Profile.swift:27`). Die Formeln stammen aus engeren Bereichen: Tanaka 2001 aus gesunden Erwachsenen, im Labor 18 bis 81 Jahre, Mifflin 19 bis 78, Keytel 18 bis 45 (8.5).

Vorschlag: Die Untergrenze auf 18 anheben oder außerhalb der Bereiche „außerhalb der Studiendaten“ anzeigen.

## Grenzfälle bei Pulsreserve und TRIMP-Gewicht

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

`reserveFraction` gibt nil zurück, wenn der Maximalpuls nicht über dem Ruhepuls liegt. `reserveThreshold` prüft das nicht und liefert dann eine Grenze unter dem Ruhepuls. `trimpWeight` nimmt jeden Anteil an: Unter 0 wird das Gewicht negativ, über 1 wächst es weiter. Anteile über 1 kommen vor, wenn ein Minutenmedian über einem Maximalpuls liegt, der noch nicht angehoben wurde (`Profile.swift:117-144`). Heute ohne Wirkung, weil `trimpWeight` noch nirgends aufgerufen wird.

Vorschlag: Vor Etappe 4 in 5.3 festlegen, ob der Anteil auf 0 bis 1 begrenzt wird. Tests für Anteile unter 0 und über 1. In `reserveThreshold` dieselbe Prüfung wie in `reserveFraction`.

## Feld-Check summiert ungültige RR-Intervalle

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

„Summe der RR je Datensatz“ zählt auch Intervalle außerhalb von 300 bis 2000 ms mit (`fieldcheck/main.swift:93`, feldcheck.md:32). Der Abgleich mit dem Puls nimmt dagegen nur gültige Intervalle. Ein einzelnes Fehlintervall wie 0 oder 65535 verschiebt die Summe.

Vorschlag: Nur gültige Intervalle summieren oder in feldcheck.md vermerken, dass die Summe ungefiltert ist.

## Dauer der Phasen mit Version 25

**Gefunden:** 20.12.2026 beim Gegencheck der Berechnungsgrundlagen.

feldcheck.md:61 und protokoll.md:105 schreiben „etwa alle 20 Minuten … rund eine Minute“. Eine Minute je 20 Minuten ergäbe etwa 4,8 % Datensätze der Version 25, gemessen sind 3,1 %. Das sind rund 40 Sekunden je 20 Minuten.

Vorschlag: Am Export prüfen und angleichen, etwa „etwa alle 20 Minuten für rund 40 Sekunden“.

## Ruhepuls mit Normalbereich

**Gefunden:** 20.12.2026 beim Abgleich von Code und Vorlage mit den berichtigten Berechnungsgrundlagen.

Das Blatt Erholung zeigt den Ruhepuls vor einem Normalbereich von 51 bis 56 Schlägen/min (`SampleData.restingRange`). Abschnitt 6.3 kennt für den Ruhepuls keinen Bereich, nur die Baseline und die Schwellen von 3 und 4 Schlägen/min über ihr an zwei Nächten in Folge. Heute sind das Beispielwerte.

Vorschlag: Mit der echten Auswertung die Baseline und den Abstand zu ihr zeigen statt eines Bereichs, oder einen Bereich in 6.3 als eigene Festlegung begründen.

## HRV als Nachtwert oder 7-Nächte-Mittel

**Gefunden:** 20.12.2026 beim Abgleich von Code und Vorlage mit den berichtigten Berechnungsgrundlagen.

Übersicht, Tag, Nacht und Analyse zeigen bei der HRV den Wert der letzten Nacht, Analyse auch vor dem Normalbereich. Abschnitt 6.2 vergleicht aber das 7-Nächte-Mittel mit dem Normalbereich, ein einzelner Nachtwert schwankt dafür zu stark. Heute sind das Beispielwerte.

Vorschlag: Mit der echten Auswertung das 7-Nächte-Mittel gegen den Normalbereich zeigen und den Nachtwert nur als Einzelwert ohne Einordnung.

## Richtwert für das Alter beim Schlafziel

**Gefunden:** 20.12.2026 beim Abgleich von Code und Vorlage mit den berichtigten Berechnungsgrundlagen.

Abschnitt 4.5 sagt, die App zeige neben dem Schlafziel den Richtwert für das Alter (7 bis 9 Stunden von 18 bis 64 Jahren, 7 bis 8 ab 65). Abschnitt 8.5 sagt, Schlaf nutze die Profilangaben nicht, und keine Seite zeigt einen solchen Richtwert. Die Doku widerspricht sich hier selbst.

Vorschlag: Erst entscheiden, ob der Richtwert erscheinen soll. Dann 4.5 oder 8.5 angleichen und den Richtwert gegebenenfalls beim Schlafziel zeigen.

**Entschieden am 20.12.2026 (Micha):** Der Richtwert steht neben dem Schlafziel. Umsetzung und Anpassung von 8.5 mit der Seite Nacht in Etappe 2, Teil E.

## Letzter Export zählt ab dem Erstellen

**Gefunden:** 20.12.2026 beim Review der Oberfläche „Höhenluft“.

`AppModel.createExport` setzt `lastExportAt`, sobald die Datei vollständig erstellt und kontrolliert ist. Bricht Micha danach „Datei teilen“ ab, liegt die Datei nur im temporären Ordner und wird beim nächsten Export gelöscht. Die rote Erinnerung ist trotzdem für 7 Tage weg. Bis dahin sagt ein Satz unter den Knöpfen, dass der Export erst in Dateien gesichert ist.

Vorschlag: Das Datum erst setzen, wenn der Teilen-Dialog mit einer Aktion abschließt (`UIActivityViewController.completionWithItemsHandler`). Dafür muss `ShareLink` einem eigenen Dialog weichen.

## Kurve von Puls heute auf Übersicht ohne Fläche

**Gefunden:** 20.12.2026 beim Abgleich mit der Vorlage „Höhenluft“.

Die Vorlage zeigt unter der kleinen Kurve von Puls heute eine Fläche. `Sparkline` in `Charts.swift` zeichnet nur die Linie.

Vorschlag: `Sparkline` eine optionale Fläche geben, wenn die Kurve auf dem iPhone zu dünn wirkt.

## Gegenprobe über den Puls am Originaltext prüfen

**Gefunden:** 20.12.2026 beim Umsetzen von Etappe 2.

Perez-Pozuelo 2022 lag nicht im Volltext vor. Mehrere Schritte der Gegenprobe sind deshalb ausgelegt (berechnungsgrundlagen.md 4.2, „Auslegungen der Gegenprobe“): Median vor der Schwelle, Regel mit 90 Minuten Wach in 4 Stunden, Suchbereich beim Aufwachen, Lage des 10-Minuten-Fensters.

Vorschlag: Am Originaltext prüfen, bevor die Grenze für „unsicher“ endgültig festgelegt wird. Bis dahin zeigt der Schlaf-Check die Abweichung beider Fenster von Michas Notizen.

## Achse senkrecht zur Haut

**Gefunden:** 20.12.2026 beim Umsetzen von Etappe 2.

Der Armwinkel nach van Hees braucht die Achse senkrecht zur Haut. Welche der drei Achsen des Armbands das ist, ist unbekannt. Die App rechnet vorerst mit z.

Vorschlag: Der Schlaf-Check rechnet jede Nacht mit allen drei Achsen. Die Achse mit der kleinsten Abweichung von den Notizen wird festgelegt.

## Lage mit Betrag nahe 0

**Gefunden:** 20.12.2026 im Review von Etappe 2.

Ein Nullvektor (0, 0, 0) gilt als gültige Lage, also als getragen und völlig ruhig. Ein getragener Sensor misst aber immer etwa 1 g. Ob das Armband solche Werte schickt, etwa im ersten Datensatz nach dem Laden, ist offen.

Vorschlag: Der Schlaf-Check zählt Sekunden mit einem Betrag unter 0,5 g. Kommen sie vor, verlangt die App beim Lesen einen Mindestbetrag.

## Fehlende Tests der Schlaferkennung

**Gefunden:** 20.12.2026 im Review von Etappe 2.

Nicht abgedeckt sind:
- die Grenze 11:00 Uhr für die Regel 18 bis 18 Uhr und der Rückfall, wenn der Tag von 18 bis 18 Uhr kein Fenster findet
- bei der Gegenprobe über den Puls zwei gleich lange Fenster, sich kreuzende Ränder und die Grenze 90/91 Minuten
- der SRI über die Zeitumstellung

Außerdem bliebe `DeriveTests` beim Upgrade von Schema 2 auf 3 grün, wenn der Puls dabei neu abgeleitet würde (`heartSamples(...).count == 3`).

Vorschlag: Mit Teil D ergänzen, bevor die Seite Nacht echte Werte zeigt.

