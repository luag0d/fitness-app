# Berechnungsgrundlagen

Stand 20.12.2026. Dieses Dokument hält fest, welche Werte die App aus den Daten des WHOOP 4.0 berechnet, auf welcher wissenschaftlichen Grundlage das geschieht und wie die Werte dargestellt werden. Es ist das Ergebnis einer Literaturrecherche, noch nicht von eigenem Code. Gerechnet wird erst, wenn echte Tagesdaten vom eigenen Armband vorliegen.

Alle Werte sind eigene Näherungen und keine medizinischen Messwerte. Die App erkennt keine Rhythmusstörungen und stellt keine Diagnosen.

## 1. Grundsätze

1. **Nur zeigen, was sich belegen lässt.** Jeder Wert hat eine publizierte Berechnung oder ist als eigene Festlegung gekennzeichnet.
2. **Richtwerte statt Scores.** Wo es unabhängige Richtwerte gibt (Schlafdauer, Schlafeffizienz, Bewegung pro Woche), ordnet die App den Wert daran ein. Wo es keine gibt (HRV, Ruhepuls, Aktivierung), vergleicht sie mit dem eigenen Normalbereich.
3. **Keine nachgebauten WHOOP-Skalen.** Strain 0–21, Recovery in Prozent und Stress 0–3 sind Erfindungen von WHOOP mit unveröffentlichten Formeln. Eine Umrechnung darauf lässt sich nicht begründen.
4. **Grob passend reicht.** Ziel sind brauchbare Richtwerte für den Alltag, keine Laborgenauigkeit. Bekannte Fehlergrößen stehen bei jedem Wert dabei.
5. **Originaldaten bleiben erhalten.** Wird eine Berechnung verbessert, lassen sich die Tage aus den Originalpaketen neu rechnen.

### Evidenzstufen in diesem Dokument

| Stufe | Bedeutung |
|---|---|
| **belegt** | Verfahren ist publiziert und gegen einen Goldstandard geprüft, am besten am WHOOP selbst |
| **eingeschränkt** | Verfahren ist etabliert, hat aber bekannte Schwächen oder ist nur an anderen Geräten geprüft |
| **schwach** | Zusammenhang ist im Labor belegt, im Alltag oder am Handgelenk aber unzuverlässig |
| **eigene Festlegung** | Dafür gibt es keinen publizierten Standard, wir legen etwas Plausibles fest und prüfen es an echten Daten |

Wie gründlich jede Quelle geprüft wurde, steht in Abschnitt 9.

## 2. Datengrundlage

Das Armband schickt keine reine Lichtkurve des Sensors, sondern pro Sekunde einen von der Firmware vorverarbeiteten Datensatz (Typ 47, Version 24, siehe [protokoll.md](protokoll.md)):

| Feld | Verwendung | Stand |
|---|---|---|
| Zeit (Unix) | Zeitachse aller Berechnungen | am Gerät bestätigt |
| Puls | Belastung, Pulskurve, Ruhepuls | am Gerät bestätigt |
| RR-Intervalle (ms) | HRV, Atemfrequenz | am Gerät plausibel, nachts in 78 % der Sekunden vorhanden. Eignung für die HRV zeigt erst der RMSSD der Nächte |
| Lage (Beschleunigung) | Schlaferkennung, bewegungslose Fenster | am Gerät bestätigt: 3 × float32 in g |
| Hautkontakt | Tragezeit, Ausschluss ungültiger Abschnitte | Byte 55 trägt nicht. Die Tragezeit kommt stattdessen aus den Lücken, weil das Armband abgelegt nichts aufzeichnet |
| Rohwerte SpO2, Temperatur, Atmung | werden gespeichert, noch nicht ausgewertet | nur aus wearable, noch zu prüfen |

Stand nach dem Feld-Check vom 19.12.2026, Einzelheiten in [feldcheck.md](feldcheck.md).

### 2.1 Genauigkeit im Schlaf (belegt)

Die Herzschläge erkennt die Firmware von WHOOP. Die Studien prüften Werte aus dieser Erkennung. Die Intervalle, die das WHOOP 4.0 per Bluetooth an die App schickt, und die Rechnung der App hat keine Studie geprüft:

| Studie | Gerät und Vergleich | Puls | HRV (RMSSD) |
|---|---|---|---|
| Miller 2022, 53 Personen, eine Nacht | WHOOP 3.0 gegen EKG im Schlaflabor, Intervalle von WHOOP geliefert, Mittel über die Nacht | im Mittel 0,3 Schläge/min zu niedrig, einzelne Nächte −2,3 bis +1,6 | im Mittel 4,5 ms zu niedrig, einzelne Nächte ±7,6 ms um diesen Wert |
| Bellenger 2021, 6 Personen | WHOOP 2.0 gegen EKG, letzte 5 Minuten der letzten Tiefschlafphase aus Dateien des Herstellers | Abweichung höchstens 0,2 Schläge/min | Abweichung 1,3 bis 4,9 ms |
| Dial 2025, 13 Personen, 288 Nächte zu Hause | WHOOP 4.0 gegen Brustgurt (Polar H10). Verglichen wurden die Nachtwerte der WHOOP-App, von Hand abgeschrieben und zur letzten Tiefschlafphase gewichtet | im Mittel 1,4 Schläge/min zu niedrig | im Mittel 0,8 ms zu niedrig, einzelne Nächte −12,5 bis +10,9 ms, mittlerer Fehler 8 % |

- Für Puls und HRV des WHOOP 4.0 im Schlaf gibt es nur die Prüfung gegen einen Brustgurt, keine gegen ein klinisches EKG. Den Puls am Tag hat Van Oost 2025 gegen ein EKG geprüft (Abschnitt 2.2).
- Die Studien von Miller und Bellenger stammen aus einem Labor, das von WHOOP gefördert wird.

### 2.2 Genauigkeit bei Bewegung (eingeschränkt)

| Studie | Bedingung | Mittlerer Fehler des Pulses |
|---|---|---|
| Moghaddam 2025, 28 Personen, WHOOP 4.0 gegen Brustgurt | Ruhe | Handgelenk 2,9 %, Oberarm 2,5 % |
| | Laufband mit steigender Last | Handgelenk 6,0 %, Oberarm 1,9 % |
| | Burpees | Handgelenk 17,2 %, Oberarm 12,1 % |
| Van Oost 2025, 24 Personen, WHOOP 4.0 gegen EKG | Sitzen, Stehen, Gehen mit Wechseln | 11,6 % je Sekunde, 8,5 % über 10 Sekunden, 10,0 % über 60 Sekunden. Einzelwerte bis ±34 Schläge/min daneben |

**Folgen für die App:**

- Sekundenwerte des Pulses werden nie einzeln bewertet. Belastung und Zonen rechnen mit dem Median je Minute. Das ist eine eigene Festlegung: Van Oost 2025 prüfte Mittelwerte über 10 und 60 Sekunden, nicht den Median, und über 10 Sekunden war der Fehler am kleinsten.
- Am Oberarm misst das Armband bei Bewegung deutlich genauer. Die App weist beim Training darauf hin.
- Bei Übungen mit starker Armbewegung ist der Puls unzuverlässig.

### 2.3 HRV nur in Ruhe

Die aus dem Pulssignal abgeleitete Variabilität stimmt in Ruhe ausreichend mit dem EKG überein, bei Bewegung und manchen mentalen Belastungen oft nicht mehr (Schäfer & Vagedes 2013. Menghini 2019). **HRV wird nur im Schlaf und ergänzend in bewegungslosen Fenstern ausgewertet.**

### 2.4 Weitere Grenzen

- **Ladezeit:** Am Ladegerät zeichnet das Armband nichts auf, und der erste Datensatz danach hat Puls 0 (eigener Test).
- **Abgelegt:** Auch abgelegt zeichnet das Armband nichts auf. Es entsteht eine Lücke, kein Abschnitt mit Puls 0 (Feld-Check).
- **Tragezeit:** Getragen ist jede Sekunde mit einem Datensatz der Version 24 und gültiger Lage, auch mit Puls 0. Lücken bis 60 Sekunden gelten noch als getragen, gemessen vom Ende einer Sekunde bis zur nächsten. Eigene Festlegung, wird an eigenen Nächten geprüft. Code: `WearTime` in `SleepDetection.swift`, Ablage der Lage je Sekunde in `SQLiteStore` (Tabelle `motion_seconds`, in 1/10.000 g).
- **Ohne gültige Uhrzeit:** keine Aufzeichnung, etwa nach leerem Akku, bis die App beim nächsten Verbinden die Uhr stellt. Das klappt seit dem 19.12. mit SET_CLOCK in 9 Bytes (Feld-Check, siehe [protokoll.md](protokoll.md#uhrzeit-des-armbands)).

## 3. Vorverarbeitung

### 3.1 RR-Intervalle bereinigen (eingeschränkt)

Fehlende, doppelte oder falsch erkannte Schläge verfälschen die HRV stark. In der Prüfung des WHOOP 2.0 gegen EKG stimmten ungefilterte Intervalle schlechter mit dem EKG überein als gefilterte, laut den Autoren in kleinem bis mäßigem Maß. Zu starkes Filtern verschlechterte die Übereinstimmung wieder (Bellenger 2021).

- **Stufe 1, grob:** Intervalle außerhalb von 300 bis 2000 ms verwerfen. Eigene Festlegung.
- **Stufe 2:** Verfahren nach Lipponen & Tarvainen (2019).
  - Es bildet zwei Hilfsreihen: die Differenz aufeinanderfolgender Intervalle und die Abweichung jedes Intervalls vom Median über 11 Intervalle, also das Intervall selbst und je 5 davor und danach.
  - Jede Reihe hat ihre eigene mitlaufende Schwelle: 5,2 × die halbe Spanne zwischen dem unteren und oberen Viertel der Beträge, berechnet über ein Fenster von 91 Werten, also der Schlag selbst und je 45 davor und danach.
  - Ein Schlag über der Schwelle ist noch kein Artefakt. Erst feste Regeln entscheiden das anhand typischer Muster und ordnen ihn einer Art zu: Extraschlag, fehlender Schlag, zusätzlich erkannter Schlag, zu langes oder zu kurzes Intervall. Schläge ohne passendes Muster bleiben normale Schläge.
  - Berichtete Güte: simulierte fehlende und zusätzliche Schläge zu 100 % erkannt, echte Extraschläge zu 97 % bei 99,9 % richtig belassenen normalen Schlägen. Am schwersten zu erkennen waren leicht verschobene Schläge, danach blieben Fehler der HRV bis knapp 8 %. Geprüft wurde an simulierten Fehlern und echten Extraschlägen, nicht an Pulsintervallen vom Handgelenk, wo ungenau getroffene Pulswellen typisch sind. Ob das Verfahren dort trägt, zeigt erst ein Vergleich mit einem Brustgurt.
  - Die Autoren sind Gründer von Kubios.
- **Umgang mit auffälligen Intervallen:** Sie werden entfernt. Über die entstandene Lücke hinweg wird keine Differenz gebildet. Eigene Festlegung, abweichend vom Verfahren: Lipponen & Tarvainen korrigieren auffällige Schläge je nach Art. Die RMSSD der App ist deshalb nicht direkt mit Werten vergleichbar, die Kubios korrigiert hat, etwa der Referenz in Dial 2025.
  - Peltola 2012 gibt wieder, dass Löschen für die RMSSD nicht empfohlen wird. Gemeint ist dort Löschen mit Aneinanderschieben der Intervalle.
  - Das Belassen der Lücke schnitt für die RMSSD in einer Simulation an EKG-Daten am besten unter den geprüften Verfahren ab (Morelli 2019, 30 bis 70 % fehlende Werte, Autoren mit Firmeninteressen). Leitlinien bevorzugen für die HRV allgemein Interpolation (Quigley 2024, Carter 2026).
- **Fenster verwerfen:** Ein 5-Minuten-Fenster wird nicht ausgewertet, wenn mehr als 5 % der Schläge auffällig sind. Eigene Festlegung. Die Zahl ist aus Dial 2025 übernommen, dort galt sie aber je Nacht und für den Brustgurt (von Kubios korrigierte Schläge). Munoz 2015 verwarf Aufzeichnungen ab mehr als 5 % interpolierten Intervallen. Einen festen Standard gibt es nicht. Üblich ist laut Peltola 2012, mindestens 80 % normale Intervalle zu verlangen. In einzelnen Studien wurden 1 bis 30 % der Intervalle bearbeitet. Bei kurzen Reihen können schon weniger als 5 % bearbeitete Intervalle die RMSSD verändern.

**Vorbehalt:** Die Veröffentlichung von Lipponen & Tarvainen ist nicht frei zugänglich. Die Zahlen 5,2, 91 und 11 stammen aus frei verfügbaren Beschreibungen des Verfahrens und sind vor der Umsetzung am Originaltext zu prüfen. Dasselbe gilt für Einzelheiten, die nur die Code-Umsetzungen zeigen: Negative Abweichungen vom Median werden vor der Normierung verdoppelt, und die Zuordnung zu den Arten nutzt feste Grenzen (0,13 und 0,17 sowie 3 für die normierte Medianabweichung). Das Handbuch von Kubios beschreibt die Prüfung auf fehlende und zusätzliche Schläge abweichend mit der doppelten Schwelle. Umgesetzt wird das Verfahren eigenständig.

### 3.2 HRV als RMSSD (belegt)

```
RMSSD = Wurzel( Mittelwert( (RR[i+1] − RR[i])² ) )
```

- RMSSD bildet die Aktivität des Parasympathikus ab und ist in kurzen Fenstern stabil.
- **Fensterlänge:** 5 Minuten, das ist der übliche Mindestwert. 2 Minuten aus derselben Ruhemessung im Liegen hängen sehr eng mit 4 bis 5 Minuten zusammen (lnRMSSD r = 0,99, Munoz 2015, 3.387 Personen). Im Gruppenmittel gibt es kaum einen Unterschied, der Einzelwert weicht aber bis etwa ±18 % ab. Bei Gesunden in Ruhe kann 1 Minute reichen, wenn Artefakte sorgfältig entfernt werden (Shaffer & Ginsberg 2017, ähnlich Shaffer 2020). Austauschbar mit 5 Minuten sind solche Werte laut beiden Übersichten nicht.
- **Logarithmus:** Für Vergleiche über Tage wird der natürliche Logarithmus (lnRMSSD) verwendet. Er macht die Verteilung annähernd normal und den Messfehler gleichmäßiger.
- **Keine Frequenzmaße:** Das Verhältnis LF/HF hängt von der Atmung ab und bildet das Nervensystem nicht verlässlich ab (Billman 2013). Im Schlaf ist es schlecht wiederholbar (Herzig 2017).

### 3.3 Bewegungslose Fenster (eingeschränkt)

Ein Fenster gilt als bewegungslos, wenn sich die Lage des Armbands darin nicht nennenswert ändert und es durchgehend getragen wird, die Daten also keine Lücke haben. Das Vorgehen folgt Presby 2023: Fenster von 5 Minuten, alle 30 Sekunden weitergeschoben, nur ohne Bewegung im Beschleunigungssensor. Die Schwelle für „keine Bewegung“ ist eine eigene Festlegung und wird an echten Daten bestimmt.

### 3.4 Eigene Baseline (belegt)

Ruhepuls, HRV und Aktivierung werden immer gegen den eigenen Normalbereich gestellt.

**Warum:**

- In einer Auswertung von 92.457 Erwachsenen liegt der normale Ruhepuls je nach Person zwischen 40 und 109 Schlägen/min. Alter, Geschlecht, BMI und Schlafdauer erklären davon höchstens 10 %. Innerhalb einer Woche liegen höchster und niedrigster Tageswert derselben Person typischerweise nur etwa 3 Schläge/min auseinander (Quer 2020).
- Für die HRV gilt dasselbe: Der Mittelwert in Studien liegt bei 42 ms, die Spanne zwischen den Studien bei 19 bis 75 ms (Nunan 2010), und sie sinkt mit dem Alter auf etwa die Hälfte (Voss 2015).

**Wie stark die eigenen Werte von Nacht zu Nacht streuen:**

| Wert | Streuung bei derselben Person | Quelle |
|---|---|---|
| Ruhepuls im Schlaf | rund 4 % als Mittel der Nacht. Etwa 5 Schläge/min oder 9 % als 5-Minuten-Wert am Ende der letzten Tiefschlafphase | Mishica 2022, Miller 2020 (WHOOP-Nutzer) |
| RMSSD im Schlaf | rund 9 bis 12 % als Wert der Nacht, 27 % als 5-Minuten-Wert am Ende der letzten Tiefschlafphase | Mishica 2022, Miller 2020 |
| lnRMSSD im Schlaf | etwa 6 %, je nach Person 3 bis 12 %, aus 10 Minuten Tiefschlaf. Wegen des Logarithmus nicht mit der Streuung der RMSSD in Millisekunden vergleichbar | Costa 2019 |
| Atemfrequenz im Schlaf | etwa 0,5 Atemzüge/min, rund 3 % | Miller 2020 |

Eine einzelne Nacht sagt deshalb wenig. Bewertet werden Mittelwerte über mehrere Nächte (Abschnitt 6).

**Zeitraum:**

- 28 Tage, einstellbar. Diesen Zeitraum nutzen die Studien, auf die sich die Berechnungen stützen (Presby 2023, Nuuttila 2022, Vesterinen 2016, Javaloyes 2019). Ein veröffentlichter Vergleich von 14 und 28 Tagen wurde nicht gefunden. WHOOP nutzt für den Stress nach eigenen Angaben 14 Tage.
- **Anlaufzeit:** Der Ruhepuls hat bei über 80 % der Personen nach 7 Nächten eine stabile Baseline (Alavi 2022). Für die HRV zeigt die App die Einordnung ab 14 Nächten als vorläufig. Das ist eine eigene Festlegung.

### 3.5 Puls je Minute und über den Tag (eigene Festlegung)

Grundlage aller Pulswerte ist der Minutenwert, nie die einzelne Sekunde (Abschnitt 2.2).

- **Sekundenwerte:** Nach jedem Download im Vordergrund, beim Öffnen und nach Mitternacht liest die App den Puls jedes Datensatzes aus den gespeicherten Originalpaketen und legt ihn je Sekunde ab. Puls 0 wird nicht übernommen, ebenso Datensätze einer anderen Formatversion als 24. Version 25 trägt an dieser Stelle keinen Puls (siehe [protokoll.md](protokoll.md)). Liefert das Armband eine Sekunde doppelt, gilt der zuletzt gelesene gültige Wert (Version 24, Puls über 0).
- **Minutenwert:** Median der Sekunden einer Minute. Eine Minute zählt nur mit mindestens 20 Sekunden Daten. Weniger reicht nicht, um einzelne Ausreißer abzufangen. Die Zahl 20 ist eine eigene Festlegung.
- **Stundenwert** im Diagramm „Puls heute“: Mittel der Minutenwerte der Stunde. Stunden ohne Minutenwert bleiben eine Lücke.
- **Spanne je Stunde:** tiefster bis höchster Minutenwert der Stunde, hinter dem Stundenwert. Ein Lauf von 20 Minuten mit 128 in einer sonst ruhigen Stunde mit 70 ergibt ein Mittel von rund 89. Erst die Spanne zeigt die 128.
- **Tief, Mittel, Hoch:** niedrigster Minutenwert, Mittel aller Minutenwerte und höchster Minutenwert des Tages.
- **Jetzt:** der letzte Minutenwert, wenn er höchstens 15 Minuten alt ist. Sonst steht dort „um HH:MM“ mit der Uhrzeit dieser Minute.
- **Tag:** 0 bis 24 Uhr nach dem Kalender des iPhones. Am Tag der Zeitumstellung hat er 23 oder 25 Stunden.

Code: `HeartDay.swift` in BandKit, Ablage der Sekundenwerte in `SQLiteStore` (Tabelle `heart_seconds`).

## 4. Schlaf

### 4.1 Begriffe

| Kennzahl | Definition |
|---|---|
| Schlaffenster | vom Einschlafen bis zum endgültigen Aufwachen |
| Schlafdauer | Summe der Schlafabschnitte im Schlaffenster |
| Wachzeit | Schlaffenster minus Schlafdauer |
| Aufwachphasen | Anzahl der Wachphasen über 5 Minuten |
| Schlafeffizienz | Schlafdauer ÷ Schlaffenster × 100 |
| Regelmäßigkeit | wie ähnlich die Schlaf- und Wachzeiten von Tag zu Tag sind |
| Schlafphasen | Aufteilung der Schlafdauer in Leicht, Tief und REM |

**Abweichung von der Lehrbuch-Definition:** Die Schlafeffizienz bezieht sich üblicherweise auf die Zeit im Bett, also einschließlich der Einschlafdauer. Das Armband weiß nicht, wann man sich zum Schlafen hingelegt hat. Die App rechnet deshalb im Schlaffenster, wie es auch van Hees 2018 tut. Der Wert fällt dadurch höher aus.

### 4.2 Schlaf erkennen (eingeschränkt, nur an anderen Geräten geprüft, mit den Daten des Armbands noch zu prüfen)

Verwendet werden zwei veröffentlichte Verfahren mit festen Regeln. Keins braucht ein trainiertes Modell.

**Schritt 1: Armwinkel (van Hees 2015)**

```
Winkel = atan( a_z ÷ Wurzel(a_x² + a_y²) ) × 180 ÷ π
```

- `a_x`, `a_y` und `a_z` sind nicht die einzelnen Messwerte, sondern je Achse der Median über ein gleitendes Fenster von 5 Sekunden. Bei etwa einer Messung pro Sekunde sind das 5 Werte. Der Median filtert laut den Autoren Atembewegungen und Bewegungen des Bettpartners heraus. Darauf beruht die Schwelle von 5° in Schritt 3.
- `a_z` ist die Achse senkrecht zur Haut.
- Der Winkel wird danach über je 5 Sekunden gemittelt.
- Die Veröffentlichung von 2018 druckt die Formel im Text ohne Wurzel, in Abbildung 1 mit Wurzel. Maßgeblich ist die Fassung mit Wurzel wie 2015.
- Vorher kalibrieren die Autoren die Rohdaten und erkennen Zeiten, in denen das Gerät nicht getragen wurde. Die Tragezeit kommt in der App aus den Lücken in den Daten (Abschnitt 2).
- **Umsetzung in der App:** Je Achse der Median der vorhandenen Sekunden t − 2 bis t + 2, bei gerader Anzahl das Mittel der beiden mittleren Werte. Daraus der Winkel je Sekunde, dann das Mittel je 5-Sekunden-Epoche, ausgerichtet an Vielfachen von 5 Sekunden in Unix-Zeit. Epochen ohne Daten bleiben leer.
- **Welche Achse senkrecht zur Haut steht, ist am Armband unbekannt.** Die App rechnet vorerst mit z. Der Schlaf-Check (`scripts/schlafcheck.sh`) vergleicht alle drei Achsen an eigenen Nächten.

**Schritt 2: Schlaffenster (van Hees 2018)**

1. Betrag der Änderung des Winkels zwischen aufeinanderfolgenden 5-Sekunden-Werten bilden.
2. Darüber einen gleitenden Median mit 5 Minuten Fensterbreite legen.
3. Schwelle je Tag (12 Uhr bis 12 Uhr): das 10. Perzentil dieser Werte, multipliziert mit 15. In der Laborprüfung von 2018 und in GGIR wird die Schwelle auf 0,13 bis 0,50° begrenzt. Diese Grenzen stammen von Geräten mit 85 bis 100 Messungen pro Sekunde.
4. Blöcke unter der Schwelle suchen und nur die behalten, die länger als 30 Minuten dauern.
5. Lücken von weniger als 60 Minuten zwischen solchen Blöcken dazuzählen.
6. Der längste Block des Tages ist das Schlaffenster.

Den Faktor 15 haben die Autoren durch Sichtprüfung gefunden, nicht durch Optimierung.

**Eigene Festlegungen in der App:**

- Der gleitende Median über 5 Minuten reicht von 30 Epochen davor bis 29 danach und nimmt nur vorhandene Werte. Das Perzentil wird linear interpoliert.
- Die Schwelle wird dreifach mitgeschrieben: roh, begrenzt auf 0,13 bis 0,50° und angewandt. Angewandt wird vorerst nur die Untergrenze 0,13°, damit eine Schwelle von 0 nicht jedes Fenster verhindert. Ohne Obergrenze wächst die Schwelle an einem durchweg unruhigen Tag mit, dann entsteht trotzdem ein Fenster. Ob das vorkommt, zeigt der Schlaf-Check.
- Aussetzer bis 60 Sekunden gelten wie bei der Tragezeit als getragen: Ihre Epochen behalten den Winkel davor. Epochen in längeren Lücken sind nie ruhig und zählen nicht für die Schwelle. Lücken sind deshalb nie Schlaf.
- Liegt im Fenster kein einziger Schlafabschnitt, gibt es keine Nacht. Das fängt Tage ohne Schlaf oder mit abgelegtem Armband ab.
- Bei gleich langen Blöcken gilt der erste.
- Endet das Fenster zwischen 11 und 12 Uhr, rechnet die App den Tag von 18 bis 18 Uhr neu, mit eigener Schwelle (Praxis von GGIR). Findet sich dort kein Fenster, bleibt das von 12 bis 12 Uhr.

**Schritt 3: Schlaf und Wach im Fenster (van Hees 2015)**

Als Schlaf gilt jeder Abschnitt von mindestens 5 Minuten, in dem sich der Winkel von einem 5-Sekunden-Wert zum nächsten nie um mehr als 5° ändert. Alles andere im Schlaffenster ist Wachzeit.

In der App werden die Abschnitte über den ganzen Tag gesucht und dann auf das Fenster gekürzt. Aufwachphasen zählt sie nur zwischen zwei Schlafabschnitten, eine Lücke über 5 Minuten zählt mit. Die Wachzeit enthält Lücken. Eigene Festlegungen.

**Gegenprobe über den Puls (Perez-Pozuelo 2022)**

Ein zweites Verfahren bestimmt das Schlaffenster nur aus dem Puls:

- Der Puls wird vorher zu Epochen gemittelt, in der Studie zu 15 Sekunden bis 1 Minute.
- Schlaf, wenn der Puls unter dem 0,325-Quantil der eigenen 24-Stunden-Verteilung liegt (Tag ab 15 Uhr gerechnet). Das Quantil entspricht laut den Autoren etwa 8 Stunden des Tages, setzt also eine Nacht dieser Länge voraus.
- Glättung mit einem gleitenden Median über 5 Minuten, Blöcke ab 20 Minuten, Lücken bis 90 Minuten werden überbrückt. Blöcke mit mehr als 90 Minuten Wach in den 4 Stunden davor zählen nicht.
- Die Ränder werden über die Streuung des Pulses nachgeschärft (gleitende Standardabweichung über 10 Minuten, Schwelle 6 Schläge/min). Gesucht wird von 240 Minuten vor bis 60 Minuten nach der vorläufigen Grenze. Beim Einschlafen gilt die letzte, beim Aufwachen die erste Epoche mit einer Streuung ab 6 Schlägen/min.

Die App rechnet beide Fenster. Weicht Einschlafen oder Aufwachen um mehr als 60 Minuten ab, wird die Nacht als unsicher markiert. Die Grenze ist eine eigene Festlegung und wird an eigenen Nächten geprüft. Korrigieren lässt sich eine Nacht erst in einer späteren Version (Micha, 20.12.). Ein Versatz ist zu erwarten: Im Labor lag das Puls-Fenster 29 bis 55 Minuten zu kurz, das Winkel-Fenster 44 Minuten zu lang (siehe Tabelle).

**Auslegungen der Gegenprobe in der App** (der Originaltext lag nicht vor, siehe [offene-funde.md](offene-funde.md)):

- Der Median über 5 Minuten glättet den Puls vor dem Vergleich. Die Schwelle kommt aus den ungeglätteten Minutenwerten des Tages, linear interpoliert.
- Ohne 12 Stunden Minutenwerte am Tag gibt es kein Fenster. Eigene Festlegung.
- „Blöcke mit mehr als 90 Minuten Wach in den 4 Stunden davor“ wörtlich genommen fiele jede Nacht weg, weil der Abend davor wach ist. Die App begrenzt damit nur das Überbrücken: Ein Block schließt an das Fenster davor an, wenn in den 4 Stunden vor ihm, ab Beginn dieses Fensters gezählt, höchstens 90 Minuten Wach liegen.
- Die Streuung über 10 Minuten liegt mittig um die Minute (5 davor, 4 danach) und braucht mindestens 5 Werte. Beim Aufwachen sucht die App gespiegelt von 60 Minuten vor bis 240 Minuten nach der vorläufigen Grenze. Kreuzen sich die nachgeschärften Ränder, bleibt das vorläufige Fenster.

**Validierung gegen das Schlaflabor**

| Verfahren | Stichprobe | Ergebnis |
|---|---|---|
| van Hees 2015, Schlaf im Fenster | 28 Patienten einer Schlafklinik | Übereinstimmung 83 %, Schlaf zu 91 % erkannt, Wach zu 45 %, Schlafdauer im Mittel 31 min zu lang (Streuung 38 min) |
| van Hees 2018, Schlaffenster | 22 Gesunde | Einschlafzeit im Mittel 20 min zu früh, mittlerer absoluter Fehler 33 min. Aufwachzeit mittlerer absoluter Fehler 21 min. Dauer des Fensters im Mittel 2 min daneben, mittlerer absoluter Fehler 38 min |
| van Hees 2018, Schlaffenster | 28 Patienten | Einschlafzeit mittlerer absoluter Fehler 31 bis 40 min, Aufwachzeit 33 bis 47 min, Dauer 64 bis 71 min. Bei 7 von 28 lag das Fenster um mehr als 2 Stunden daneben. Effizienz etwa 9 Prozentpunkte zu hoch |
| Patterson 2023, unabhängige Nachprüfung der Regel von 2015 | dieselben 28 Patienten | Übereinstimmung 76 %, Schlaf 84 %, Wach 48 %. Einfache Regeln schätzen die Schlafkennzahlen so robust wie trainierte Modelle |
| Perez-Pozuelo 2022, Puls-Verfahren mit dem Nacht-Parametersatz (Quantil 0,80, Lücken bis 420 min) | 22 Personen mit Apple Watch, 1.154 Personen in MESA (Puls aus dem EKG) | Dauer des Schlaffensters im Mittel 29 min zu kurz, in MESA 55 min zu kurz. Das Winkel-Verfahren lag im Datensatz mit Apple Watch 44 min zu lang. Den Ganztags-Satz der App (0,325, 20, 90) haben die Autoren nur gegen Schlaftagebücher geprüft, Abweichung 9,8 und 17,6 min |
| Sansom 2023, GGIR ohne Schlaftagebuch (Fenster nach 2018, Schlaf nach 2015) | 832 Erwachsene aus der Bevölkerung, ActiGraph mit 30 Messungen pro Sekunde | Schlafdauer im Mittel 26 min zu lang (Standardabweichung 69 min), Grenzen der Übereinstimmung −109 bis +162 min, Übereinstimmung schlecht (ICC 0,38). Kurze Nächte wurden stärker überschätzt |
| Plekhanova 2023, GGIR, nur als Zusammenfassung gelesen | 30 Gesunde, eine Nacht im Schlaflabor, drei Gerätemarken an beiden Handgelenken | Fenster, Schlafdauer, Einschlaf- und Aufwachzeit im Mittel innerhalb von ±10 % des Schlaflabors, aber außer bei der Aufwachzeit mit weiten Grenzen der Übereinstimmung. Effizienz und Wachzeit stimmten schlecht überein (ICC ab 0,08) |

**Offene Punkte:**

- Alle Validierungen nutzten Beschleunigungsdaten mit 30 bis 100 Messungen pro Sekunde, alle am Handgelenk. Das Armband liefert die Lage etwa einmal pro Sekunde. Ab den 5-Sekunden-Werten rechnet das Verfahren nur mit diesen, die gleitenden Mediane bilden die Autoren aber aus den Rohdaten. Ob eine Messung pro Sekunde reicht, ist nicht belegt, eine Studie dazu wurde nicht gefunden. Am Oberarm ist das Verfahren ungeprüft. **Vor allem anderen an eigenen Nächten prüfen.**
- Das Verfahren findet nur das längste Schlaffenster des Tages. Nickerchen werden zunächst nicht ausgewertet.
- Die Autoren nennen in der Dokumentation von GGIR zwei typische Fehlbilder: Eine ungewöhnlich lange Unterbrechung des Schlafs führt dazu, dass nur eine Hälfte der Nacht erkannt wird. Bei zerstückeltem Schlaf mit langem Mittagsschlaf wird der Mittagsschlaf zum Hauptschlaf.
- Lücken in den Daten heißen nicht getragen und schließen Schlaf aus. Eigene Festlegung.

Übernommen werden nur die veröffentlichten Verfahren, kein Code aus GGIR oder anderen Projekten.

### 4.3 Genauigkeit von Dauer und Wachzeit am WHOOP

Die Tabelle zeigt, wie gut WHOOPs eigene Auswertung abschneidet. Sie ist der Maßstab dafür, was am Handgelenk überhaupt erreichbar ist.

| Studie | Gerät | Ergebnis |
|---|---|---|
| Miller 2020, 12 Personen, 86 Nächte, Bettzeiten von Hand | WHOOP 2.0/3.0 | 89 % Übereinstimmung, Schlaf zu 95 % erkannt, Wach zu 51 %. Schlafdauer im Mittel 8 min zu lang |
| Miller 2021, 6 Personen, 54 Nächte, automatisch | WHOOP 3.0 | 86 % Übereinstimmung, Schlaf zu 90 % erkannt, Wach zu 60 %. Schlafdauer im Mittel 18 min zu kurz |
| Miller 2022, 53 Personen | WHOOP 3.0 | 86 % Übereinstimmung, Schlaf zu 90 % erkannt, Wach zu 56 %. Schlafdauer im Mittel 12 min zu kurz, einzelne Nächte etwa ±61 min |
| Schyvens 2025, 40 Personen, viele mit Schlafapnoe | WHOOP 4.0 | Schlaf zu 93,6 % erkannt, Wach zu 40,1 %. Schlafdauer im Mittel 24 min zu lang, einzelne Nächte zwischen −101 und +150 min. Wachzeit 19 min zu kurz. Effizienz 4,1 Prozentpunkte zu hoch |
| Lee 2025, Metaanalyse, 24 Studien, 798 Personen | verschiedene Armbänder | Abweichung im Mittel: Schlafdauer 17 min, Effizienz 4,7 Prozentpunkte, Wachzeit 13 min |

**Folgen für die App:**

- Im Mittel liegt die Schlafdauer je nach Studie 8 bis 25 Minuten zu lang oder zu kurz. Der typische Fehler einer einzelnen Nacht liegt bei 30 bis 50 Minuten (mittlere absolute Abweichung), einzelne Nächte weichen um mehr als eine Stunde ab (Miller 2022, Schyvens 2025).
- Ruhiges Wachliegen sieht wie Schlaf aus. Nur etwa die Hälfte der Wach-Abschnitte wird erkannt. Trotzdem ist die Wachzeit keine verlässliche Untergrenze, weil auch Schlaf als Wach gezählt wird. Beim WHOOP 4.0 lag sie im Mittel 19 Minuten zu niedrig, in einzelnen Nächten aber bis etwa 74 Minuten zu hoch (Schyvens 2025). Beim WHOOP 3.0 lag sie im Mittel 13 bis 18 Minuten zu hoch (Miller 2021 automatisch, Miller 2022). Wachzeit und Aufwachphasen sind deshalb nur grobe Schätzungen.
- Beim WHOOP 4.0 fiel die Effizienz im Mittel 4,1 Prozentpunkte zu hoch aus (Schyvens 2025). Lee 2025 findet über verschiedene Armbänder eine Abweichung von 4,7 Prozentpunkten, die Richtung ist dort nicht eindeutig.

### 4.4 Richtwerte (belegt, Übertragung auf die App eingeschränkt)

| Kennzahl | gut | nicht gut | Quelle |
|---|---|---|---|
| Schlafdauer, 18 bis 64 Jahre | 7 bis 9 Stunden | unter 6 oder über 10 Stunden (18 bis 25 Jahre: über 11) | National Sleep Foundation 2015 |
| Schlafdauer, ab 65 Jahre | 7 bis 8 Stunden | unter 5 oder über 9 Stunden | National Sleep Foundation 2015 |
| Schlafdauer, 18 bis 60 Jahre | regelmäßig mindestens 7 Stunden. Über 9 Stunden ist der Nutzen laut Gremium unklar | | AASM und Sleep Research Society 2015 |
| Schlafeffizienz | ab 85 % | bis 74 % (18 bis 25 Jahre: bis 64 %) | National Sleep Foundation 2017 |
| Wachzeit nach dem Einschlafen | höchstens 20 Minuten | ab 41 Minuten (ab 65 Jahre: keine Festlegung) | National Sleep Foundation 2017 |
| Aufwachphasen über 5 Minuten | höchstens eine pro Nacht (ab 65 Jahre: höchstens zwei) | vier oder mehr | National Sleep Foundation 2017 |
| Einschlafdauer | höchstens 30 Minuten | ab 46 Minuten (ab 65 Jahre: ab 61 Minuten) | National Sleep Foundation 2017, in der App nicht messbar |

Zwischen „gut“ und „nicht gut“ liegt ein Bereich, für den sich das Gremium nicht festgelegt hat. Die App zeigt ihn neutral.

**Übertragung auf die App:**

- Die Schwellen der NSF 2017 beziehen sich auf Schlafdauer ÷ Zeit im Bett und auf eine genaue Erkennung von Wach. Die App teilt durch das kürzere Schlaffenster (Abschnitt 4.1), und das Armband erkennt Wach nur etwa zur Hälfte (Abschnitt 4.3). Ihre Effizienz liegt deshalb eher über dem Wert, den die NSF meint, und „gut ab 85 %“ wird zu leicht erreicht. Effizienz, Wachzeit und Aufwachphasen sind nur eine grobe Orientierung. Die App zeigt die Effizienz deshalb nur als Wert, ohne Einordnung (Micha, 20.12.).
- Die Richtwerte zur Schlafdauer beruhen überwiegend auf selbst berichteter Dauer. Die Kohortenstudien dahinter trennen Zeit im Bett und Schlaf oft nicht (Hirshkowitz 2015). Gemessener Schlaf liegt im Mittel deutlich unter selbst berichtetem. Gemessene 6 bis 7 Stunden zeigt die App deshalb neutral und nicht als Mangel, obwohl die AASM regelmäßig weniger als 7 Stunden mit gesundheitlichen Folgen verbindet.

**Was hinter der Schlafdauer steht:**

- In Metaanalysen großer Kohorten ist das Sterberisiko bei etwa 7 Stunden am niedrigsten. Jede Stunde weniger erhöht es um etwa 6 %, jede Stunde mehr um etwa 13 % (Yin 2017). Die Studien beruhen auf selbst berichteter Schlafdauer und zeigen einen Zusammenhang, keine Ursache.
- 14 Tage mit höchstens 6 Stunden im Bett führen zu Leistungseinbußen wie nach bis zu zwei durchwachten Nächten. Die eigene Müdigkeit spiegelt das nicht wider (Van Dongen 2003, 48 Personen).

### 4.5 Schlafziel statt errechnetem Schlafbedarf (eigene Festlegung)

WHOOP errechnet einen täglichen Schlafbedarf aus einer persönlichen Basis, der Belastung und der Schlafschuld. Die Formel ist nicht veröffentlicht. Ein geprüftes Verfahren, den individuellen Bedarf oder eine Schlafschuld aus Armbanddaten zu bestimmen, wurde nicht gefunden. Das einzige gefundene Verfahren braucht mehrere Tage verlängerten Schlaf im Labor (Kitamura 2016).

Die App rechnet deshalb gegen ein Ziel, das der Nutzer selbst einstellt, und zeigt daneben den Richtwert für sein Alter: 7 bis 9 Stunden von 18 bis 64 Jahren, 7 bis 8 Stunden ab 65 Jahren.

### 4.6 Regelmäßigkeit (belegt)

**Sleep Regularity Index (Phillips 2017)**

Der Index gibt an, wie wahrscheinlich man zu zwei Zeitpunkten im Abstand von 24 Stunden im selben Zustand ist (schlafend oder wach):

```
SRI = −100 + 200 × Anzahl der übereinstimmenden Paare ÷ Anzahl der gültigen Paare
```

- Ein Paar sind zwei Abschnitte im Abstand von genau 24 Stunden. Es stimmt überein, wenn beide Schlaf oder beide Wach sind.
- Gültig ist ein Paar nur, wenn beide Abschnitte Daten haben (Phillips 2017). Lücken zählen so nicht als Abweichung. Bei lückenlosen Daten gibt es M × (N − 1) gültige Paare, `M` ist die Zahl der Zeitabschnitte pro Tag, `N` die Zahl der Tage.
- 100 heißt jeden Tag gleich, 0 heißt zufällig.
- Lunsford-Avery 2018 schreibt die Formel für lückenlose Aufzeichnungen mit dem festen Nenner M × (N − 1), dort mit Abschnitten von 30 Sekunden. Die App rechnet mit Minuten wie Phillips 2017.
- Voraussetzung: mindestens 120 Stunden gültige Paare, also 5 Tage, gezählt nach Abzug der Zeiten ohne Daten (Windred 2024).
- **In der App:** Eine Minute ist Schlaf, wenn sie in einem Schlafabschnitt liegt, Wach, wenn das Armband getragen wurde, sonst ungültig. Schlaf geht vor. Wachphasen unter 30 Minuten zwischen zwei Schlafabschnitten zählen als Schlaf, wie im Paket sleepreg. Kalendertage mit mehr als 6 Stunden ungültiger Zeit fallen ganz heraus, wie in GGIR. Paare liegen genau 24 Stunden auseinander, auch über die Zeitumstellung. Eigene Festlegungen.

**Was dafür spricht:** In der UK Biobank (60.977 Personen mit Bewegungssensor, 7 Tage) sagt die Regelmäßigkeit die Sterblichkeit besser vorher als die Schlafdauer. Gegenüber dem unregelmäßigsten Fünftel haben die anderen ein um 20 bis 30 % niedrigeres Sterberisiko, wenn Alter, Geschlecht, Herkunft, Bewegung, soziale Lage, Rauchen, Schichtarbeit und Medikamente gegen Bluthochdruck oder Cholesterin herausgerechnet sind (Windred 2024). Nur nach Alter, Geschlecht und Herkunft bereinigt sind es 28 bis 48 %. Das ist ein Zusammenhang, kein Beweis für Ursache.

**Vergleichswerte sind nicht übertragbar.** In derselben Kohorte liegt der Median des SRI je nach Auswertung bei 81 (Windred 2024) oder bei 60 (Cribb 2023). Die App bewertet den SRI deshalb nicht gegen fremde Schwellen, sondern zeigt ihn im eigenen Verlauf.

**Zweite Kennzahl: Streuung der Einschlafzeit (Huang 2020)**

Standardabweichung der Einschlafzeit über 7 Tage, gemessen mit Bewegungssensor am Handgelenk plus Schlaftagebuch und von geschulten Auswertern bestimmt. Geprüft in einer Kohorte mit 1.992 Personen ohne Herz-Kreislauf-Erkrankung, bei der Messung im Mittel etwa 69 Jahre alt, gegen 111 Herz-Kreislauf-Ereignisse in knapp 5 Jahren:

| Streuung der Einschlafzeit | Risiko gegenüber der ruhigsten Gruppe (95-%-Konfidenzintervall) |
|---|---|
| bis 30 Minuten | Vergleichsgruppe |
| 31 bis 60 Minuten | 1,16-fach (0,64 bis 2,13), nicht gesichert |
| 61 bis 90 Minuten | 1,52-fach (0,81 bis 2,88), nicht gesichert |
| über 90 Minuten | 2,11-fach (1,13 bis 3,91) |

**In der App:** Standardabweichung der Stichprobe (n − 1) über die letzten 7 Nächte, ab 5 Nächten. Die Uhrzeiten zählen in Minuten ab 12 Uhr mittags, damit 23:30 und 00:30 nebeneinander liegen. Die App zeigt den Wert im eigenen Verlauf, ohne die Stufen. Eigene Festlegungen.

Die Grenzen in 30-Minuten-Schritten sind Auswertungsgruppen, keine geprüften Schwellen. Gesichert ist nur die Stufe über 90 Minuten, und auch sie nennen die Autoren eine vorläufige Zielgröße. Unter 45 Jahren gibt es keine Daten. Die App schätzt die Einschlafzeit ohne Tagebuch, mit einem mittleren absoluten Fehler um eine halbe Stunde (Abschnitt 4.2). Zufällige Fehler je Nacht erhöhen die gemessene Streuung, die Stufen sind deshalb nur näherungsweise übertragbar.

Für die Streuung der Schlafdauer gilt Entsprechendes: bis 60 Minuten Vergleichsgruppe, über 120 Minuten 2,14-faches Risiko. Mit 7 Tagen oder weniger fällt die Standardabweichung systematisch etwas zu klein aus, die Unregelmäßigkeit wird also unterschätzt (Fischer 2021, Simulation). Huangs Stufen beruhen selbst auf 7 Tagen. Rechnet die App über mehr Tage, liegt ihr Wert im Mittel höher als in Huangs Daten.

### 4.7 Schlafphasen (schwach)

| Quelle | Verfahren | Ergebnis |
|---|---|---|
| Miller 2020 | WHOOP, vier Phasen | 64 % Übereinstimmung, Kappa 0,47 |
| Miller 2021 | WHOOP, vier Phasen | 62 bis 63 % Übereinstimmung, Kappa 0,47 bis 0,49 |
| Miller 2022, 53 Personen | WHOOP 3.0, vier Phasen | 60 % Übereinstimmung, Kappa 0,44. Leicht 16 min zu wenig, Tief 20 min zu wenig, REM 23 min zu viel |
| Schyvens 2025 | WHOOP 4.0 | Kappa 0,37. Tief 31 min zu viel, REM 15 min zu viel, Leicht 29 min zu wenig |
| Walch 2019, 31 Personen | Puls und Bewegung der Apple Watch, trainiertes Modell | Wach, NREM, REM: 72 % Übereinstimmung, Kappa 0,28. Daten frei auf PhysioNet |
| Beattie 2017, Fonseca 2017 | Pulssignal und Bewegung am Handgelenk, vier Phasen | 69 % und 59 %, Kappa 0,52 und 0,42 |
| Radha 2019, Fonseca 2020 | neuronale Netze auf HRV aus dem EKG | 76 bis 77 %, Kappa 0,60 |
| Birrer 2024, Übersicht | Armbänder im Handel | 50 bis 65 % Übereinstimmung, Kappa 0,2 bis 0,5 |

**Was das bedeutet:**

- Alle Verfahren sind trainierte Modelle. Als Referenz dienten Daten aus dem Schlaflabor, bei Beattie 2017 Heimaufzeichnungen mit EEG. Ein geprüftes Verfahren mit festen Regeln wurde nicht gefunden.
- Die Fehler von WHOOP 3.0 und 4.0 gehen in entgegengesetzte Richtungen (Tiefschlaf einmal 20 min zu wenig, einmal 31 min zu viel). Die Phasen sind also nicht nur ungenau, sondern je nach Verfahren anders verzerrt.
- Für Zielwerte fehlt die Grundlage: Das Gremium der National Sleep Foundation fand 2017 bei der Schlafarchitektur wenig Einigkeit. Genannt werden nur für 26 bis 64 Jahre 21 bis 30 % REM und 16 bis 20 % Tiefschlaf als gut.
- Mit dem Alter sinkt der Tiefschlaf-Anteil um etwa 2 Prozentpunkte pro Jahrzehnt (Ohayon 2004). Eine neuere Metaanalyse findet dafür keinen gesicherten Effekt (Boulos 2019).

**Umgang in der App:**

- Phasen sind nachrangig und kommen erst, wenn Dauer, Wachzeit und Regelmäßigkeit an echten Nächten stimmen.
- Sie werden als grobe Schätzung gekennzeichnet. Der mittlere absolute Fehler je Phase und Nacht lag beim WHOOP 3.0 bei 31 bis 44 Minuten (Miller 2022), beim WHOOP 4.0 bei 35 bis 62 Minuten, in einzelnen Nächten über ±100 Minuten (Schyvens 2025).
- Verglichen wird nur mit dem eigenen Schnitt der letzten Wochen, ohne „gut“ oder „schlecht“.
- Umsetzung in zwei Schritten: zuerst Wach, NREM und REM mit einem kleinen Modell, das auf den Daten von Walch trainiert ist. Die Trennung von Leicht und Tief folgt nur, wenn sie an echten Nächten plausibel ausfällt. Ob ein auf Apple-Watch-Daten trainiertes Modell auf WHOOP-Daten funktioniert, ist ungeprüft. Walchs Ergebnis gilt für eine Aktivitätszählung aus Rohdaten mit etwa 50 Messungen pro Sekunde, geglätteten Puls und eine Näherung der Uhrzeit. Aus Lagewerten mit etwa einer Messung pro Sekunde lässt sich die Aktivitätszählung nicht gleich bilden. Ein Modell muss deshalb auf heruntergerechneten Daten von PhysioNet neu trainiert und an WHOOP-Nächten geprüft werden.

## 5. Belastung

Alle Berechnungen in diesem Abschnitt nutzen den Median des Pulses je Minute, nicht den Sekundenwert. Der Sekundenwert des WHOOP 4.0 ist bei Bewegung zu ungenau (Abschnitt 2).

### 5.1 Herzfrequenzreserve und Zonen (eingeschränkt)

```
Anteil = (Puls − Ruhepuls) ÷ (Maximalpuls − Ruhepuls)
```

Der Anteil an der Herzfrequenzreserve entspricht im Mittel annähernd dem Anteil an der Sauerstoffreserve: gemessen an 63 Personen mit Steigung 1,00 (Swain & Leutholtz 1997), ähnlich bei Warner 2025 (Abschnitt 5.2). An 737 inaktiven Erwachsenen war die Beziehung aber messbar verschieden, mit großer Streuung zwischen Personen (Ferri Marini 2021). Die Grenze zu moderat kann deshalb im Einzelfall um einige Prozentpunkte daneben liegen.

**Zonen nach dem American College of Sports Medicine (Garber 2011):**

| Zone | Anteil an der Herzfrequenzreserve | Anteil am Maximalpuls |
|---|---|---|
| sehr leicht | unter 30 % | unter 57 % |
| leicht | 30 bis 39 % | 57 bis 63 % |
| moderat | 40 bis 59 % | 64 bis 76 % |
| intensiv | 60 bis 89 % | 77 bis 95 % |
| nahe am Maximum | ab 90 % | ab 96 % |

**Maximalpuls:**

- Startwert: 208 − 0,7 × Alter, für Frauen und Männer gleich (Tanaka 2001, Metaanalyse aus 351 Studien mit 18.712 Personen).
- Der Fehler im Einzelfall liegt bei etwa 10 Schlägen/min. Eine Nachprüfung an 4.043 Laufbandtests von Ausdauersportlern (im Mittel 34 Jahre, zu 84 % Männer) ergibt einen RMSE von 9,2 Schlägen/min für Tanaka, 9,7 für die Formel von Nes (211 − 0,64 × Alter) und 9,8 für 220 − Alter (Kasiak 2023). Keine Formel ist im Einzelfall deutlich besser.
- **Eigene Höchstwerte ersetzen die Formel, wenn sie höher liegen.** Bei Ausbelastung im Feldtest und im Wettkampf unterscheiden sich die Höchstwerte im Mittel nicht von Laborwerten (Boudet 2002, 16 ausdauertrainierte Männer mit Brustgurt). Über Höchstwerte aus dem Alltag ohne Ausbelastung und vom Handgelenk sagt die Arbeit nichts. Bei derselben Person schwanken die Höchstwerte um etwa 6 Schläge/min. Der Median mehrerer Höchstwerte ist stabiler als ein einzelner.
- **Regel in der App (eigene Festlegung):** Es gilt der höhere Wert aus Formel und eigenem Höchstwert. Ein eigener Höchstwert zählt nur als Minutenmedian und erst, wenn er mehrfach erreicht wurde. Einzelne Sekundenspitzen zählen nie, weil die Messung am Handgelenk Ausreißer erzeugt.
- **Grenzen dieser Regel:** Ein veröffentlichtes Verfahren, den Maximalpuls aus Alltagsdaten eines Armbands zu schätzen, wurde nicht gefunden. Empfohlen ist ein Belastungstest mit EKG oder geprüftem Brustgurt, sonst eine Formel (Schumann 2025).
  - Die Filter fangen einzelne Spitzen ab, aber keine Fehler, die über Minuten anhalten und sich bei gleicher Bewegung wiederholen. Bei Burpees lag der Puls des WHOOP 4.0 am Handgelenk im Mittel 11 Schläge/min zu hoch, die obere 95-%-Grenze der Übereinstimmung lag bei +54 Schläge/min (Moghaddam 2025). Weil die Regel den höheren Wert nimmt, wirken nur Fehler nach oben, und zwar dauerhaft.
  - Liegt der echte Maximalpuls unter der Formel, und das betrifft bei einer Streuung von etwa 10 Schlägen/min ungefähr jeden Zweiten, beginnt die moderate Zone zu spät: je Schlag zu viel um 0,4 Schläge. Beheben lässt sich das nur mit einem gemessenen Wert, der von Hand eingetragen wird (Abschnitt 8.5).

**Ruhepuls:**

- Welcher Ruhepuls in die Formel gehört, ist nicht einheitlich festgelegt. Die Belege zur Messung des Ruhepulses nennt die Übersicht INTERLIVE unzureichend (Schumann 2025). Liegend und sitzend gemessene Werte führen zu spürbar verschiedenen Zonen (Peters 2021).
- Der Puls im Schlaf liegt unter dem Ruhepuls im Wachen, je nach Studie und Messweise um etwa 4 bis über 20 Schläge/min (Speed 2023, Matsuura 2019). Jeder Schlag weniger senkt die Grenze zur moderaten Zone um 0,6 Schläge. Liegt der Schlafwert 8 Schläge/min tiefer, beginnt die moderate Zone etwa 5 Schläge/min früher.
- Welcher Wert der richtige Bezug ist, ist strittig. In einer kleinen Prüfung gegen die Sauerstoffreserve passte die Reserve mit dem Puls im Schlaf am besten (Matsuura 2019, 12 Personen). INTERLIVE empfiehlt den Puls der Nacht, als niedrigstes gleitendes 2-Stunden-Mittel im Schlaf, und den Ruhepuls im Wachen nur, wenn keine Nachtdaten vorliegen (Schumann 2025). Die Prüfung von Warner 2025 lief dagegen mit dem Ruhepuls der Uhr, nicht mit einem Nachtwert. Die Schwelle lag dort am oberen Rand des Zielbereichs (Abschnitt 5.2).
- **Eigene Festlegung:** Für die Zonen gilt der Ruhepuls im Wachen, berechnet als Median der bewegungslosen Wachfenster der letzten 28 Tage (Abschnitt 7.3). Bis genug Tage vorliegen, gilt der Ruhepuls der Nacht, mit Hinweis. INTERLIVE verlangt für Vergleiche über die Zeit durchgehend dasselbe Verfahren. Der Wechsel vom Nacht- zum Wachwert verschiebt die Zonengrenzen und damit Minuten und TRIMP.

### 5.2 Bewegung pro Woche (Richtwert belegt, Zählung eingeschränkt)

Die WHO empfiehlt Erwachsenen pro Woche mindestens 150 bis 300 Minuten moderate oder mindestens 75 bis 150 Minuten intensive Ausdauerbewegung oder eine gleichwertige Mischung, dazu Krafttraining an mindestens zwei Tagen. Jede Dauer zählt, eine Mindestlänge je Einheit gibt es nicht mehr (WHO 2020).

**Was dahinter steht:**

| Studie | Ergebnis |
|---|---|
| Arem 2015, 661.137 Personen, Selbstauskunft | Sterberisiko gegenüber Inaktiven: unter dem Richtwert −20 %, beim Ein- bis Zweifachen −31 %, beim Zwei- bis Dreifachen −37 %. Auch beim Zehnfachen kein Schaden |
| Ekelund 2019, 36.383 Personen, Bewegungssensor | Im aktivsten Viertel etwa halb so hohes Sterberisiko wie im inaktivsten. Der größte Teil des Effekts ist bei rund 24 Minuten moderater bis intensiver Bewegung pro Tag erreicht |
| Stamatakis 2022, 25.241 Personen ohne Sport | Drei kurze intensive Phasen von 1 bis 2 Minuten am Tag gehen mit 38 bis 40 % niedrigerem Sterberisiko einher |

**Zählweise in der App:**

- Gezählt werden Minuten ab 40 % der Herzfrequenzreserve, pro Kalenderwoche.
- Intensive Minuten (ab 60 %) zählen doppelt. Die US-Leitlinie von 2018 nennt das ausdrücklich: 2 Minuten moderat entsprechen 1 Minute intensiv. Die WHO sagt es nicht wörtlich, es folgt aus 150 zu 75.
- Eine Minute zählt nur, wenn sich das Armband bewegt hat. Sonst würde ein erhöhter Puls durch Hitze oder Aufregung als Bewegung gezählt. Eigene Festlegung, angelehnt an Phillips 2025.
- Krafttraining kann das Armband nicht bewerten.

**Grenze dieser Zählweise:** WHO und US-Leitlinie definieren moderat auf zwei Wegen: absolut mit 3 bis unter 6 MET und relativ zur eigenen Leistungsfähigkeit mit 5 bis 6 auf einer Skala von 0 bis 10. 40 bis 59 % der Herzfrequenzreserve ist die Übertragung nach dem ACSM. Die Studien zur Wirkung messen dagegen meist absolut oder per Selbstauskunft.

- **Prüfung:** Das Zählen ab 40 % ist gegen Atemgasmessung geprüft (Warner 2025, 74 gesunde Erwachsene). Als die Uhr moderat meldete, lagen die Personen im Mittel bei 43 % der Sauerstoffreserve (40 bis 44 %), am oberen Rand des vorab festgelegten Bereichs von 37 bis 43 %. Die Schwelle setzt also eher etwas spät ein. Geprüft wurde im Labor beim Gehen auf dem Laufband in Stufen von 5 Minuten, mit einer Apple Watch. Die Zählung im Alltag, der Minutenmedian, das WHOOP und die Grenze von 60 % sind ungeprüft.
- **Vergleich mit einer festen Grenze:** Gegenüber 3 MET zählt die App bei den meisten Erwachsenen weniger Minuten, mehr nur bei sehr geringer Fitness. Bei Warner lag 3 MET beim Gehen im Mittel bei 25 % der Herzfrequenzreserve. In einer Kohorte mit 4.234 Personen von 55 bis 64 Jahren lag die feste Grenze für 95 % zu niedrig (Fridolfsson 2023, Bewegungssensor). Die App nennt den Wert deshalb „Minuten nach eigener Intensität“.

### 5.3 Tagesbelastung als TRIMP (eingeschränkt)

Banisters Trainingsimpuls:

```
TRIMP = Σ über alle gezählten Minuten:  Anteil × A × e^(B × Anteil)

Männer:  A = 0,64   B = 1,92
Frauen:  A = 0,86   B = 1,67
```

Das Gewicht steigt exponentiell mit der Intensität. Die Konstanten bilden den Anstieg des Blutlaktats bei stufenweise gesteigerter Belastung nach.

Die Exponenten B stimmen in allen gefundenen Fassungen überein, der Vorfaktor A nicht: In der Literatur stehen 0,64 und 0,86 wie oben, 0,64 für alle oder gar kein Vorfaktor. Die App folgt Shaw 2020. A ändert nur die absolute Höhe, das Verhältnis zwischen Frauen und Männern und das Mittel ohne Angabe des Geschlechts, nicht den Vergleich mit dem eigenen Schnitt.

**Was dafür spricht:**

- TRIMP hängt mit Ausdauer-Anpassungen deutlich besser zusammen als das subjektive Belastungsempfinden: r = 0,63 gegenüber 0,06 für die Veränderung der maximalen Sauerstoffaufnahme (Clemente 2025, Metaanalyse). Der Wert gilt für alle pulsbasierten TRIMP-Varianten zusammen, aus 6 Studien mit 102 Teamsportlern. Einen eigenen Wert für Banister nennt die Arbeit nicht. Die Autoren stufen die Sicherheit der Aussage als sehr niedrig ein.
- Von den pulsbasierten Verfahren sind ohne Labor Banister, die Zonenpunkte nach Edwards und Stagno berechenbar. Banister hat keine Sprünge an Zonengrenzen.

| Alternative | Warum nicht |
|---|---|
| Edwards 1993, Punkte 1 bis 5 für fünf Zonen von 50 bis 100 % des Maximalpulses | Zonen und Gewichte sind willkürlich gesetzt, Sprünge an den Grenzen |
| Lucia 2003, drei Zonen nach Atemschwellen | braucht einen Labortest |
| Stagno 2007, fünf Zonen mit Laktatgewichten | an 8 Hockeyspielern bestimmt |
| Manzi 2009, individuelles TRIMP | braucht einen Laktattest, an 8 Läufern geprüft |

**Bekannte Schwächen:**

- Mäßige Wiederholgenauigkeit: Bei identischen Einheiten schwankt TRIMP um 15,6 %, der Puls selbst nur um 3,9 % (Wallace 2014, 10 Freizeitsportler).
- Die Konstanten gelten für alle gleich und stammen aus einer allgemeinen Laktatkurve.
- Krafttraining und kurze Intervalle werden unterschätzt, weil der Puls die Last dort schlecht abbildet.
- Die Studien zur Aussagekraft stammen fast alle aus dem Sport, überwiegend aus Leistungs- und Teamsport, einzelne mit Freizeitsportlern (Manzi 2009, Wallace 2014). Belege für die Allgemeinbevölkerung fehlen weitgehend.

**Abweichungen vom Original (eigene Festlegungen):**

- Das Original rechnet mit dem mittleren Puls einer Trainingseinheit. Die App summiert pro Minute. Bei 17 Leistungsschwimmern lag die Summe über Teilstücke (je 50 m und Pause) im Mittel etwa 9 % über dem Wert aus dem mittleren Puls, bei höherer Intensität mehr, weil der Mittelwert wechselnde Intensität unterschätzt (García-Ramos 2015). Auf eine Minutensumme über den Tag lässt sich die Zahl nicht übertragen.
- Die App rechnet über den ganzen Tag statt je Einheit. Gezählt werden nur Minuten ab 40 % der Herzfrequenzreserve und mit Bewegung. Sonst machten die vielen Minuten knapp über dem Ruhepuls einen großen Teil der Tagessumme aus. Für solche Pulswerte außerhalb von Trainingseinheiten war Banisters Formel nicht gedacht (Phillips 2025). Eine begutachtete Schwelle dafür gibt es nicht. Die einzige gefundene Beschreibung einer Ganztags-Variante zählt ab 30 %, gewichtet 30 bis 40 % vermindert und erst ab 40 % voll (Phillips 2025, nicht begutachtet). Die App lässt den leichten Bereich ganz weg.
- Der Wert ist damit ein eigener Index und nicht mit TRIMP-Werten aus der Literatur vergleichbar.
- Für den Tageswert gibt es keinen wissenschaftlichen Zielwert. Angezeigt wird er im Vergleich mit dem eigenen Schnitt der letzten Wochen. Die Empfehlung für den Tag setzt darauf einen eigenen Rahmen (5.6).

### 5.4 Was die App bewusst nicht zeigt

| Kennzahl | Grund |
|---|---|
| Verhältnis von akuter zu chronischer Last mit „optimalem Bereich“ 0,8 bis 1,3 (Gabbett 2016) | aus Cricket, Rugby und Australian Football abgeleitet. Spätere Prüfungen finden keine Belege für den Nutzen und raten davon ab (Impellizzeri 2020, Wang 2020) |
| Monotonie und „Strain“ nach Foster 1998 | an 25 Personen entwickelt, nur individuelle Schwellen |
| Fitness- und Form-Kurven nach Banister | die Parameter lassen sich nur sehr ungenau schätzen und hängen stark voneinander ab, zur Steuerung taugen sie nicht (Hellard 2006) |
| Nachbau von WHOOP Strain | siehe 5.5 |

Stattdessen zeigt die App die Summe der Belastung über 7 und über 28 Tage als einfachen Verlauf, ohne Verhältniszahl und ohne Bewertung.

### 5.5 WHOOP Strain

WHOOP beschreibt Strain als Zahl von 0 bis 21, angelehnt an die Borg-Skala und nicht linear. Nach Frey 2026 fasst sie kardiovaskuläre, muskuläre und kognitive Last zusammen. Eine veröffentlichte Formel oder unabhängige Prüfung wurde nicht gefunden. In einer kleinen Studie hängt der Wert nur schwach mit dem Belastungsempfinden zusammen (Frey 2026, 11 Personen, r = 0,29). Die App bildet die Skala nicht nach.

### 5.6 Empfehlung für den Tag (eigene Festlegung, geplant für Etappe 4)

Wunsch von Micha (20.12.2026): Die App zeigt, wie viel Belastung heute sinnvoll ist, mit Zahl und dem Rest, der heute noch offen ist. Ein geprüftes Verfahren dafür gibt es nicht. WHOOP beschreibt sein Belastungsziel nur allgemein als Bereich „based on your Recovery score“, ohne Formel und ohne unabhängige Prüfung. Die App setzt die Empfehlung deshalb aus belegten Bausteinen zusammen. Die Verknüpfung und alle Faktoren sind eigene Festlegungen.

**Belegte Bausteine:**

- **Training nach der HRV:** In den Trainingsstudien entscheidet das 7-Tage-Mittel der HRV gegen den eigenen Normalbereich (Mittelwert ± 0,5 Standardabweichungen über 4 Wochen, 6.2):
  - Im Bereich: moderat oder intensiv.
  - Außerhalb, **darunter wie darüber**: nur leicht oder Pause, bis der Wert die Mitte des Bereichs wieder erreicht. Einen Wert darüber deutet Vesterinen 2016 als mögliche Überlastung, Nuuttila 2022 wertet ihn ebenfalls als negativ. Kiviniemi 2007 erlaubte bei höheren Werten intensives Training, mit anderer Messung (morgens im Stehen, Grenze Mittelwert − 1 Standardabweichung).
  - Nuuttila 2022 steuerte den Laufumfang in Stufen: alle drei Marker normal ergibt +5 %, zwei halten, höchstens einer −25 % und keine Intervalle.
  - Den Ruhepuls nutzt keine dieser Regeln.
  - Im Mittel verbessert die Steuerung die Leistung nicht nachweisbar (6.6). Belegt ist die Richtung, nicht die Höhe.
- **Kurzer Schlaf:** Eine einzelne Nacht mit höchstens 6 Stunden Schlaf, verglichen mit mehr als 6, senkt die Leistung im Mittel um 7,6 %: Ausdauer −5,6 %, Kraft −2,9 %, anaerob −6,3 % (Craven 2022, 69 Studien, 89 % Männer, sehr uneinheitlich).
  - Früh aufstehen wirkt stärker als spät ins Bett gehen, nachmittags stärker als morgens.
  - Das Belastungsempfinden steigt (Kong 2025).
  - Bei Ausdauer hing die Wirkung nicht vom Ausmaß des Schlafverlusts ab, längere Einheiten litten stärker (Lopes 2023).
  - Eine geprüfte Schwelle gibt es nicht, 6 Stunden ist die Einschlussgrenze von Craven.
  - Ein höheres Verletzungsrisiko nach kurzem Schlaf ist bei Erwachsenen nicht belegt (Dobrosielski 2021).
- **Sprung in der Tageslast:** Bei 5.205 Läufern erhöhte ein einzelner Lauf, der mehr als 10 % länger war als der längste der letzten 30 Tage, die Verletzungsrate: um das 1,64-Fache bei 10 bis 30 % mehr, um das 2,28-Fache bei mehr als dem Doppelten. Der Vergleich mit der Vorwoche und das Verhältnis von akuter zu chronischer Last trugen nicht (Frandsen 2025, Beobachtungsstudie, Laufstrecke statt Pulslast).

**Vorläufige Regel (eigene Festlegung, Faktoren werden im Plan zu Etappe 4 an eigenen Daten festgelegt):**

| Stufe | Wann | Pulsbereich | Rahmen für die Tagesbelastung |
|---|---|---|---|
| Intensiv möglich | Erholung „Normal“ und letzte Nacht mindestens 6 h Schlaf | moderat und intensiv, 40 bis 89 % der Herzfrequenzreserve | bis zu einem eigenen harten Tag |
| Moderat | Erholung „Normal“, aber unter 6 h Schlaf | moderat, 40 bis 59 % | bis zu einem eigenen gewöhnlichen Trainingstag |
| Leicht oder Pause | Erholung „Unter Normal“ oder „Über Normal“ | höchstens moderat, keine intensiven Minuten | höchstens drei Viertel eines gewöhnlichen Trainingstags (−25 % nach Nuuttila 2022) |

- Die Erholung gilt hier mit dem 7-Nächte-Mittel der HRV, wie in den Trainingsstudien (offener Fund „HRV als Nachtwert oder 7-Nächte-Mittel“).
- Der Pulsbereich steht in Schlägen pro Minute, gerechnet aus Ruhe- und Maximalpuls wie in 5.1.
- **Der Rahmen bezieht sich nicht auf den einfachen Schnitt.** Der enthält Ruhetage, ein gewöhnlicher Trainingstag liegt weit darüber. Grundlage sind die Tage mit Belastung der letzten 28 Tage, etwa ihr Median als gewöhnlicher und ein hohes Perzentil als harter Tag.
- **Obergrenze:** nie mehr als 10 % über dem höchsten Tag der letzten 30 Tage, in Anlehnung an Frandsen 2025.
- **Heute noch offen** = Rahmen minus bisherige Belastung des Tages. Ist der Rahmen erreicht, steht dort „Rahmen erreicht“.
- Ohne 28 Tage Daten gibt es keine Zahl, nur die Richtung.
- Die Empfehlung ist eine Orientierung, kein optimaler Wert und kein Schutz vor Verletzungen. Krafttraining und kurze Intervalle bildet die Pulslast schlecht ab (5.3).

## 6. Erholung

### 6.1 Messgrößen der Nacht (eingeschränkt)

- **HRV:** RMSSD je gültigem 5-Minuten-Fenster, gemittelt über das ganze Schlaffenster, danach logarithmiert.
- **Ruhepuls:** mittlerer Puls über dieselben Fenster.

**Warum die ganze Nacht:**

- Miller 2022 prüfte das Mittel der ganzen Nacht aus Intervallen des WHOOP 3.0. Bei Dial 2025 war nur die Referenz, der Brustgurt, ein Mittel der ganzen Nacht, der Wert des WHOOP war zur letzten Tiefschlafphase gewichtet. Die eigene Rechnung auf Daten des WHOOP 4.0 ist ungeprüft.
- Der Wert der ganzen Nacht streut von Nacht zu Nacht am wenigsten: 9 bis 12 % gegenüber 13 bis 16 % am Ende und 21 % am Anfang der Nacht. Eine Messung im Liegen nach dem Aufwachen streute 19 bis 23 % (Mishica 2022, 11 jugendliche Sportler, nachts mit Bettsensor, morgens mit Pulsmesser von Polar). Mishica bildet den Nachtwert als Mitte einer Ausgleichsgeraden durch 3-Minuten-Werte, nicht als Mittel aller Fenster.
- Die Wiederholbarkeit ist hoch: Übereinstimmung zwischen zwei Nächten für die ganze Nacht 0,98 beim Puls und 0,97 bei lnRMSSD (Nuuttila 2022, 15 Freizeitläufer, EKG-Gerät). Über alle drei geprüften Abschnitte, also ganze Nacht, 4 Stunden und Morgenwert, lag die Übereinstimmung bei 0,97 bis 0,98 für den Puls und 0,92 bis 0,97 für lnRMSSD.
- Ähnlich zuverlässig ist ein Abschnitt von 4 Stunden, der 30 Minuten nach dem Zubettgehen beginnt (Nuuttila 2022). Nach lockerem Training unterschied er sich nicht von der ganzen Nacht, nach harter Belastung reagierte er stärker. Austauschbar sind beide Werte also nicht. Dass er als Ausweichlösung dient, falls kurze oder zerstückelte Nächte den Mittelwert verzerren, ist eine eigene Festlegung. Bei Nächten unter 4,5 Stunden gibt es ihn nicht vollständig.

**Warum nicht nur der Tiefschlaf:** WHOOP bildet Ruhepuls und HRV nach eigenen Angaben als Mittel über den Schlaf, gewichtet zur letzten Tiefschlafphase hin. Am Handgelenk wurde diese Phase aber im Mittel um 35 Minuten verschoben erkannt, mit Grenzen von ±183 Minuten. Die Übereinstimmungsgrenzen von lnRMSSD mit dem EKG wachsen dadurch von höchstens 6,6 % auf 22,3 %, für RMSSD in Millisekunden von etwa 25 % auf 110 % (Bellenger 2021). Die App verwendet die Schlafphasen für die HRV nicht.

**Änderung gegenüber der ersten Fassung:** Der Ruhepuls war als niedrigster 5-Minuten-Wert der Nacht geplant. Die geprüften Verfahren nutzen den Mittelwert der Nacht.

### 6.2 Normalbereich der HRV (eingeschränkt)

Verfahren angelehnt an Plews und Buchheit und an die Studien zu HRV-gesteuertem Training (Vesterinen 2016, Javaloyes 2019). Genau diese Kombination nutzt keine der geprüften Arbeiten:

```
Wert          = Mittelwert von lnRMSSD über die letzten 7 Nächte
Normalbereich = Mittelwert der letzten 28 Nächte ± 0,5 × Standardabweichung
```

- Der 7-Tage-Mittelwert hing bei trainierten Triathleten stärker mit der Leistungsfähigkeit zusammen als ein einzelner Tag, der Zusammenhang blieb aber klein und unsicher (r etwa −0,25 statt −0,02). Ab 3 bis 4 Tagen gab es keinen weiteren Zugewinn (Plews 2014). Mindestens 3 gültige Nächte pro Woche gelten für Trainierte. Bei Freizeitsportlern, deren Werte stärker schwanken, nennen die Autoren etwa 5.
- Die Grenze ist die kleinste lohnende Veränderung, ein bewusst enges Band. Plews 2012 rechnete sie als 0,5 × Variationskoeffizient der Tageswerte von lnRMSSD aus den ersten 2 Wochen. Um den Mittelwert gelegt ist das rechnerisch dasselbe wie ± 0,5 Standardabweichungen. Buchheit 2014, Mitautor von Plews 2012, schreibt Plews 2012 dagegen den Faktor 1 zu, die Herkunft ist also nicht ganz einheitlich.
- Die Form Mittelwert ± 0,5 Standardabweichungen über 4 Wochen stammt aus Vesterinen 2016 und Javaloyes 2019. Vesterinen mittelte RMSSD ohne Logarithmus aus Morgenmessungen. Nuuttila 2022 nutzte Nachtwerte vom Handgelenk, aber aus einem 4-Stunden-Abschnitt und als 3-Tage-Wert.
- Wie oft Werte außerhalb liegen: Beim Kontrollathleten von Plews 2012 lag etwa jedes dritte Wochenmittel außerhalb, je zur Hälfte darüber und darunter (eine Person, wenige Wochen). Einzelwerte lagen deutlich häufiger außerhalb.
- Die Standardabweichung wird über die einzelnen Nächte gerechnet, wie bei Plews 2012 und in den Trainingsstudien mit 28 Tageswerten (Manresa-Rocamora 2021). Carrasco-Poyatos 2020 rechnet sie vermutlich über die 7-Tage-Mittel, das ergibt ein engeres Band.
- **Bezug:** Die Trainingsstudien mit 7-Tage-Mittel nutzten einen festen Bezugszeitraum von 3 bis 4 Wochen, der beibehalten oder einmal erneuert wurde (Manresa-Rocamora 2021, Vesterinen 2016). Welche Variante besser ist, ist offen. Der gleitende Bezug der App schließt die 7 Nächte des aktuellen Werts ein. Eine Änderung in diesen Nächten zieht den Bezug deshalb selbst mit, bei 28 Tagen um rund ein Viertel (eigene Überschlagsrechnung). Ein über Wochen sinkender Wert verschiebt den Bezug laufend. Nuuttila 2022 sah bei einem laufend erneuerten Bezug ein langsames Abwandern der Grenzen. Vesterinen 2016 fordert außerdem, den Bezug nicht unter starkem Stress oder Krankheit zu erheben. Im gleitenden Bezug der App landen solche Nächte zwangsläufig.
- **Genauigkeit am WHOOP 4.0:** Je Nacht wich der auf die eigene Streuung bezogene Wert der WHOOP-App im Mittel um 0,32 Standardabweichungen vom Brustgurt ab (Dial 2025). Einzelne Nächte sind für ein Band von ± 0,5 Standardabweichungen also zu ungenau, deshalb wird das 7-Nächte-Mittel verglichen. Wie genau die eigene Rechnung ist, zeigt erst ein Vergleich mit einem Brustgurt.
- Einordnung der Größe: Für Ruhe-HRV allgemein nennt Buchheit 2014 eine kleinste bedeutsame Zunahme von etwa 3 %, hochgerechnet aus Gruppenmitteln nach Aufbauphasen. Für Abnahmen ist sie nicht untersucht. Kurze Ruhemessungen schwanken von Tag zu Tag um etwa 12 %, das gilt nicht für den Wert der ganzen Nacht. Einen praktischen Nutzen sieht Buchheit für keine Schwelle belegt.

**Nur als Verlauf, ohne Schwelle:** die Streuung von lnRMSSD innerhalb der Woche und das Verhältnis von lnRMSSD zum Schlagabstand. Das Verhältnis empfiehlt Buchheit 2014 bei Sportlern, um eine Sättigung zu erkennen. Die Streuung von Tag zu Tag nennt er einen vielversprechenden, noch spekulativen Ansatz und hält sie nur bei täglichen Messungen für sinnvoll. Schwellen nennt er für keins von beiden.

### 6.3 Auffälliger Ruhepuls (eingeschränkt)

Regel aus dem Verfahren „NightSignal“ (Alavi 2022, 3.318 Personen, ausgewertet mit Fitbit und Apple Watch), soweit nicht anders gekennzeichnet nach Studie und veröffentlichtem Code:

- **Nachtmittel:** NightSignal bildet es aus Pulswerten ohne Schritte zwischen 0 und 7 Uhr. Die App nimmt den mittleren Puls im Schlaffenster (Abschnitt 6.1). Die Schwellen sind auf die Größe von NightSignal abgestimmt.
- **Baseline:** Median der Nachtmittelwerte aller bisherigen Nächte. Eine einzelne fehlende Nacht wird mit dem Mittel aus Vor- und Folgenacht aufgefüllt.
- Pulswerte, Nachtmittel und Median werden auf ganze Schläge/min abgeschnitten, bevor sie verglichen werden.
- **Hinweis:** an zwei Nächten in Folge mindestens 3 Schläge/min über der Baseline, sofern nicht schon Auffällig.
- **Auffällig:** an zwei Nächten in Folge mindestens 4 Schläge/min über der Baseline.
- Ab 7 Nächten nutzbar. Das ist eine eigene Festlegung, NightSignal selbst kennt keine Mindestzahl. Sie beruht darauf, dass die Baseline bei über 80 % der Personen nach 7 Nächten auf ± 2 Schläge/min stabil ist (Alavi 2022).

Geprüft wurde nur die Stufe Auffällig, mit Fitbit und Apple Watch und nur an Covid-Infektionen: 80 % der Fälle erkannt, wenn die Warnung irgendwann in den 21 Tagen vor Symptombeginn kam, und 88 % der unauffälligen Zeiten richtig belassen. Für die Stufe Hinweis gibt es keine Kennzahlen. Als allgemeiner Hinweis auf Belastung ist die Regel ungeprüft. Häufige Fehlalarme kamen von Alkohol, Belastung und hartem Training.

Zur Einordnung: Bei einem Fünftel der Menschen schwankt der Ruhepuls in mindestens einer Woche um 10 Schläge/min oder mehr (Quer 2020).

### 6.4 Darstellung in drei Stufen (eigene Festlegung)

Die beiden Bausteine sind veröffentlicht, ihre Verknüpfung zu drei Stufen ist eine eigene Festlegung:

| Stufe | Bedingung |
|---|---|
| Normal | HRV im Normalbereich und Ruhepuls nicht auffällig |
| Unter Normal | HRV unter dem Normalbereich oder Ruhepuls auffällig |
| Über Normal | HRV über dem Normalbereich und Ruhepuls nicht erhöht |

- Das brauchbarste Warnsignal ist ein über mehrere Nächte erhöhter Ruhepuls bei gesunkener HRV, zum Beispiel bei einem Infekt oder zu viel Training.
- Eine ungewöhnlich hohe HRV ist nicht automatisch gut, sie kann auf übermäßige parasympathische Aktivität hinweisen (Buchheit 2014). Die Stufe wird nur als Abweichung gezeigt. In den Trainingsstudien zählt ein Wert über dem Bereich wie einer darunter (5.6).
- Bei niedrigem Puls, also einem Schlagabstand über 1000 ms, kann die HRV trotz hoher Vagusaktivität sinken (Sättigung). Sinkt die HRV zusammen mit dem Ruhepuls, deutet Buchheit 2014 das bei guter Anpassung nicht als Warnzeichen. Die Stufe „Unter Normal“ berücksichtigt das bisher nicht.
- Zur Stufe zeigt die App immer die beiden Werte, aus denen sie entsteht.

### 6.5 Was die Nachtwerte außer Erholung verändert (belegt)

| Einfluss | Wirkung | Quelle |
|---|---|---|
| Alkohol | in den ersten 3 Stunden Schlaf Puls +1,4 / +4,0 / +8,7 Schläge/min und RMSSD −2,0 / −5,7 / −12,9 ms bei wenig / mittel / viel Alkohol | Pietilä 2018, 4.098 Personen |
| Spätes hartes Training | maximales statt leichtes Training, das 2 Stunden vor der gewohnten Einschlafzeit endet: Ruhepuls +3,9 Schläge/min, HRV −14 %. Endet es 4 Stunden vorher, sind es noch etwa +2,9 Schläge/min. Der fehlende Effekt ab 4 Stunden Abstand gilt nur für den Schlaf selbst | Leota 2025, 14.689 WHOOP-Nutzer, Nachtwerte der WHOOP-App |
| Spätes Zubettgehen | 30 Minuten später als üblich: Ruhepuls +0,2 Schläge/min | Faust 2020 |
| Zyklus | RMSSD in der zweiten Zyklushälfte niedriger, in 8 von 10 Studien, je nach Studie um 3 bis 9 % | de Jager 2026, Übersicht über 10 Studien |
| Infekt | Ruhepuls steigt, oft vor den ersten Symptomen | Alavi 2022, Mishra 2020 |

Die App zeigt diese Liste als mögliche Ursachen, wenn die Stufe „Unter Normal“ erscheint.

### 6.6 Warum kein Prozentwert

- WHOOP nennt als Eingänge für Recovery Ruhepuls, HRV, Atemfrequenz, Schlafdauer und -qualität, Hauttemperatur und Blutsauerstoff. Die Gewichte sind nicht veröffentlicht, eine unabhängige Prüfung wurde nicht gefunden.
- Eine Übersicht über 14 zusammengesetzte Scores von 10 Herstellern stellt fest, dass kein Hersteller seine Formel offenlegt und kaum einer Belege vorlegt (Doherty 2025). Einen veröffentlichten, geprüften Erholungs-Score gibt es nicht.
- Training nach der HRV zu steuern verbessert die Leistung im Mittel nicht nachweisbar: Zwei Metaanalysen finden Effekte von 0,08 und 0,20, beide nicht signifikant (Düking 2021, Manresa-Rocamora 2021). Nachweisbar sind Vorteile bei Werten unterhalb der Höchstleistung (0,30, laut Autoren mittelgroß) und bei der HRV selbst (0,50).

## 7. Aktivierung in Ruhe (statt „Stress“)

### 7.1 Was sich messen lässt (schwach)

**Im Labor** verändert mentale Belastung Puls und HRV messbar. Eine Metaanalyse von 12 Studien mit EKG findet unter Belastung im Mittel 142 ms kürzere Abstände zwischen den Herzschlägen und eine um 12 ms niedrigere RMSSD, bei großer Streuung zwischen den Studien (Castaldo 2015). Die oft zitierte Arbeit von Kim 2018 ist trotz ihres Titels keine rechnerische Metaanalyse, sondern eine Übersicht über 37 Arbeiten. Sie nennt die Veränderungen der HRV selbst uneinheitlich.

**Im Alltag** trägt das kaum:

| Studie | Ergebnis |
|---|---|
| Martinez 2022, 657 Personen, 14.695 Befragungen über 8 Wochen, Garmin-Armband | Die HRV-Maße erklären im Schnitt 1 % der Schwankung des berichteten Stresses, im besten Zeitfenster (8 bis 18 Uhr) 2,2 %. RMSSD wurde vorab aussortiert, weil es sich mit anderen Maßen überschneidet. Über seinen Zusammenhang mit Stress sagt die Arbeit deshalb nichts. Auch der mittlere Schlagabstand sagte den Stress nicht vorher |
| Vaessen 2021, Übersicht über 36 Alltagsstudien mit 135 Auswertungen | Nur 35 % der Auswertungen zeigen einen Zusammenhang in der erwarteten Richtung |
| Siepe 2025, 781 Personen, Garmin, 3 Monate | Gemessener und berichteter Stress decken sich bei den meisten Personen nicht |
| Rosenbach 2025, 60 Personen im Labor, Garmin-Stress-Score | Der Score folgt vor allem dem Puls (r 0,74 bis 0,85). Mit dem momentan berichteten Stress hängt allein der Puls nachweisbar zusammen, weder der Score noch ein HRV-Maß |
| van de Ven 2024, 197 Personen, EKG im Labor | Puls um Bewegung, Haltung und Aktivität bereinigt. Belastungsmomente im Einzelfall erkannt mit Trefferquote 0,32 und Genauigkeit 0,31 |
| Pieper 2007 und 2010, 73 Lehrkräfte, 4 Tage | Grübeln und belastende Ereignisse heben den Puls um etwa 2 bis 3 Schläge/min |
| Presby 2023, 1.778 WHOOP-Nutzer, 8.928 als belastend protokollierte Arbeitsphasen, von WHOOP-Angestellten verfasst | Ruhepuls während der Phase und bis 30 min danach erhöht. HRV währenddessen nur als Trend (P = 0,06), 90 bis 300 min danach niedriger |

**Was das Signal bedeutet:**

- Es bildet körperliche Aktivierung ab, nicht gefühlten Stress. Freudige Aufregung senkt die HRV genauso (Schwerdtfeger & Gerteis 2014). In einer Prüfungswoche ging die gemessene Aktivierung sogar zurück (Tutunji 2023).
- Auch der Hersteller des Garmin-Verfahrens definiert „Stress“ als erhöhte Aktivierung, ausdrücklich ohne Aussage, ob sie positiv oder negativ ist (Firstbeat, nach Teisala 2014).
- Im Einzelfall erklären Puls und HRV etwa 1 bis 3 % des berichteten Stresses. Die Effekte im Gruppenmittel liegen bei 2 bis 9 Schlägen/min.

Die App nennt den Wert deshalb „Aktivierung in Ruhe“.

### 7.2 Der Puls trägt den Wert, nicht die HRV (eingeschränkt)

- Am Handgelenk wird der Puls unter allen Bedingungen genauer gemessen als die HRV. Die HRV ist nur in ruhigem Sitzen brauchbar, Handbewegungen und mentale Belastung verschlechtern sie (Menghini 2019, 40 Personen. Schäfer & Vagedes 2013).
- Mit dem momentan berichteten Stress hängt in Rosenbach 2025 nur der Puls zusammen.
- In Presby 2023 reagiert während der Belastung der Puls, die HRV erst danach.

**Folge:** Die Aktivierung wird aus dem Puls berechnet. RMSSD wird in denselben Fenstern mitgeführt, wenn mindestens 2 Minuten lückenlose Intervalle vorliegen, und nur ergänzend gezeigt. Für RMSSD in Ruhe im Liegen reichten 2 Minuten (Munoz 2015, 3.387 Personen, r = 0,99 zum Wert aus 4 bis 5 Minuten derselben Aufzeichnung, siehe Abschnitt 3.2). Für bewegungslose Fenster am Tag, im Sitzen oder Stehen und am Handgelenk ist das nicht geprüft.

### 7.3 Berechnung

Angelehnt an Presby 2023, das einzige gefundene veröffentlichte Verfahren für Tageswerte am Handgelenk:

1. **Fenster:** 5 Minuten, alle 30 Sekunden weitergeschoben, nur ohne Bewegung und nur, wenn das Armband durchgehend getragen wurde, die Daten also keine Lücke haben (Abschnitt 3.3).
2. **Wert je Fenster:** mittlerer Puls aus den Sekundenwerten der Firmware. Das ist eine eigene Festlegung: Presby nennt für den Puls je Fenster keine Formel und rechnet ihn aus den Schlagabständen des optischen Sensors.
3. **Baseline:** eigener Median für dieselbe Stunde des Tages über 28 Tage. Puls und HRV folgen einem Tagesrhythmus: Nach dem Aufwachen steigt der Puls etwa 2,5 Stunden lang und bleibt dann rund 10 Stunden nahezu gleich.
4. **Abweichung:** Puls des Fensters minus Baseline, in Schlägen pro Minute, zusammengefasst in Abschnitte von 30 Minuten. Presby bezieht jede Abweichung zusätzlich auf die 30 Minuten vor dem Ereignis. Die App kennt keinen Ereigniszeitpunkt und misst nur den Abstand zur Baseline. Dauern und Größen aus Presby gelten für den doppelten Vergleich und lassen sich nur ungefähr übertragen.
5. **Nach dem Training ausblenden:** Nach einem harten Lauf war der Ruhepuls bis 3,5 Stunden deutlich erhöht, nach einem mittleren bis 4,5 Stunden. Danach lag er noch um 1 bis 2 Schläge/min höher, aber nicht mehr signifikant. Nach leichten Läufen war er nicht erhöht. Die HRV blieb nach mittleren und harten Läufen mindestens 4,5 bis 5 Stunden gesenkt. Weil die Studie nur 5 Stunden beobachtet hat, ist das bei der HRV ein Mindestwert. Untersucht wurden nur Läufe, eingeteilt nach der Zeit in Pulszonen mit einem nicht veröffentlichten Verfahren von WHOOP. Die App blendet 3,5 Stunden aus. Das deckt mittlere Läufe nicht ganz ab, und wann ein Training als mittel oder hart gilt, muss die App selbst festlegen. Die vollständige Erholung des Herzens nach Ausdauertraining dauert bei leichter Belastung bis 24 Stunden, an der Schwelle 24 bis 48 Stunden und nach hochintensiver Belastung mindestens 48 Stunden (Stanley 2013, Übersicht). Der Rest des Tages wird deshalb markiert. Nach hochintensiven Einheiten kann auch der Folgetag betroffen sein.

**Voraussetzungen:**

- Die Studie verlangt mindestens 25 Tage Daten in 28 Tagen. Die App zeigt die Einordnung ab 14 Tagen als vorläufig und ab 25 Tagen ohne Vorbehalt. Die 14 Tage sind eine eigene Festlegung.

**Eigene Festlegungen:**

- Die Grenzen für „erhöht“ und „stark erhöht“. Eine geprüfte Schwelle in Schlägen pro Minute gibt es für Tageswerte nicht. Vorgesehen ist die Lage in der eigenen Verteilung für diese Stunde. Die Grenzen werden an echten Daten bestimmt.
- Eine Abweichung zählt erst, wenn sie mindestens 7,5 Minuten anhält. Die Dauer ist an Verkuil 2016 angelehnt.

**Bewusst nicht umgesetzt:** Verfahren, die den durch Bewegung erklärbaren Anteil herausrechnen. Myrtek tut das beim Puls („zusätzliche Herzfrequenz“), Verkuil 2016 und Brown 2020 übertragen die Idee auf die HRV. Sie brauchen eine fortlaufende Bewegungsstärke: Verkuil nutzte einen Beschleunigungssensor an der Brust mit 64 Messungen pro Sekunde, gemittelt je 30 Sekunden. Eine Mindestrate nennen die Arbeiten nicht. Dass die Lage des Armbands mit etwa einem Wert pro Sekunde dafür nicht reicht, ist eine eigene Einschätzung. Dazu kommt teils eine Eichung je Person, und die Verfahren sind nur an kleinen Gruppen geprüft.

### 7.4 Was den Wert außer Stress hebt

| Einfluss | Größenordnung | Quelle |
|---|---|---|
| Training | Puls nach harten Läufen bis 3,5 h, nach mittleren bis 4,5 h erhöht, nach leichten nicht. Vollständige Erholung des Herzens je nach Intensität bis 24 h, 24 bis 48 h oder mindestens 48 h | Presby 2023 (nur Läufe), Stanley 2013 |
| Alkohol | in den ersten 3 Stunden Schlaf Puls +1,4 / +4,0 / +8,7 Schläge/min und RMSSD −2,0 / −5,7 / −12,9 ms bei wenig / mittel / viel Alkohol | Pietilä 2018, 4.098 Personen |
| Mahlzeiten | Herzleistung 30 bis 60 min nach dem Essen am höchsten, nach kleinen Mahlzeiten nach 2 h wieder normal | Waaler 1991, nur 4 Personen |
| Mittagspause | zwischen 12 und 13 Uhr lag der Puls stärker über dem durch Bewegung erklärbaren Maß, bei etwas weniger Bewegung. Die Mittagspause als Ursache ist nur vermutet | Myrtek 1999, 86 Beschäftigte |
| Infekt, Impfung, Reisen, Höhenwechsel, Schlafmangel | heben den Puls ebenfalls | Alavi 2022 |
| Haltung | Liegen, Sitzen und Stehen verändern den Puls messbar, und nach Belastung bleibt er auch ohne messbare Bewegung erhöht. Bewegungslos heißt also nicht ruhend | van de Ven 2024 |

Die App kann diese Ursachen nicht unterscheiden. Sie zeigt die Liste als Hinweis am Wert.

### 7.5 Was die App nicht behauptet

- Sie erkennt keinen psychischen Stress und keine Gefühle.
- Der Wert muss nicht zum eigenen Empfinden passen.
- Er ist nicht mit den Stress-Werten von WHOOP oder Garmin vergleichbar. Für WHOOPs Skala von 0 bis 3 gibt es keine veröffentlichte Formel und keine unabhängige Prüfung.
- Er sagt nichts über Cortisol, Burnout oder Krankheit.

### 7.6 Besser belegt: der Trend über mehrere Nächte

Ruhepuls und HRV im Schlaf sind der tragfähigere Hinweis auf anhaltende Belastung. Im Schlaf stimmt die Messung am Handgelenk, Haltung, Bewegung und Mahlzeiten spielen keine Rolle, und es gibt einen Versuch mit Zufallszuteilung: Eine Belastung vor dem Einschlafen senkt die HRV im Schlaf (Hall 2004, 59 Personen). Belastung und Grübeln am Tag wirken bis in die Nacht nach (Brosschot 2007). Auch dieser Trend ist nicht eindeutig, weil Alkohol, Infekte und Training dasselbe bewirken. Er wird in Abschnitt 6 berechnet.

## 8. Weitere Werte

### 8.1 Atemfrequenz im Schlaf (eingeschränkt)

Der Herzschlag wird beim Einatmen schneller und beim Ausatmen langsamer. Aus dieser Schwankung lässt sich die Atemfrequenz ablesen.

**Verfahren (Natarajan 2021, für Fitbit veröffentlicht):**

1. Die RR-Intervalle im Schlaf in 5-Minuten-Blöcke ohne Überlappung teilen und bereinigen (Bewegung, fehlende Schläge). Bei Bewegung lässt sich das Verfahren nicht anwenden.
2. Jeden Block auf 512 gleichmäßige Stützstellen umrechnen, den Mittelwert abziehen und das Leistungsspektrum bilden (Hann-Fenster, Fourier-Transformation).
3. Die Spektren aller Blöcke der Nacht mitteln. Alle weiteren Schritte laufen einmal auf dem gemittelten Spektrum, nicht je Block.
4. Den Hintergrund abziehen: Der Logarithmus der Leistung wird unterhalb einer unteren Grenze f1 und oberhalb einer oberen Grenze f2 je durch eine Gerade beschrieben, dazwischen durch einen glatten kubischen Übergang. Der Rest nach dem Abzug wird mit einem Medianfilter der Breite 3 geglättet und mit einem kubischen Spline auf die ursprüngliche Auflösung gebracht.
5. Am höchsten Gipfel des Rests die Frequenzen links und rechts suchen, an denen er auf das 0,6065-Fache der Gipfelhöhe fällt. Ihre Mitte ist die Atemfrequenz, die halbe Breite ihre Streuung σ.
6. f1 und f2 auf Atemfrequenz ± 3σ setzen und die Schritte 4 und 5 wiederholen, bis sich die Atemfrequenz um weniger als 1 % ändert, höchstens 5-mal. Start ist f1 = 0,1367 Hz und f2 = 0,333 Hz, ausgewertet wird bis 0,5 Hz (8,2 bis 30 Atemzüge/min).
7. Der Nachtwert gilt nur, wenn er zwischen 10 und 26 Atemzügen/min liegt und sich der Gipfel klar vom Rauschen abhebt: Gipfelhöhe minus Mittel des Rests zwischen 1/300 und 0,1367 Hz, geteilt durch dessen Standardabweichung, mindestens 2,5. Unter 10 droht eine Verwechslung mit langsamen Blutdruckwellen, über 26 ist das Spektrum zu schwach.

Natarajan erhält so einen Wert mit Streuung je Nacht. Ein Median über Werte einzelner Fenster kommt im geprüften Verfahren nicht vor.

**Schlafphasen:** Für die Verteilung in der Bevölkerung nahm Natarajan den Tiefschlaf, wenn er die Schwelle von 2,5 erreichte, sonst den Leichtschlaf, und ließ den REM-Schlaf weg. Dort ist die Atemfrequenz höher. Die Prüfung gegen den Atemsensor lief über alle Schlafphasen. Die App erkennt keine Schlafphasen (Abschnitt 4.7) und wertet den ganzen Schlaf aus. Das entspricht der Prüfung, nicht aber der Verteilung unter „Einordnung“.

**Genauigkeit:**

- Fitbit gegen Atemsensor an der Nase: mittlerer absoluter Fehler 0,46 Atemzüge/min (52 Messungen an 28 Personen, über alle Schlafphasen).
- WHOOP gegen Schlaflabor: Abweichung im Mittel 1,8 %, Streuung 6,7 % (Berryhill 2020, 32 Personen, von WHOOP mitverfasst). Geprüft wurde der eigene, nicht veröffentlichte Algorithmus von WHOOP. Das Verfahren von Natarajan ist nur an Fitbit geprüft, mit den Daten des Armbands noch nicht.
- Auf einzelnen kurzen Fenstern im Wachen ist das Verfahren ungenau (±5 Atemzüge/min, Charlton 2016). Erst die Mittelung über die Nacht macht es brauchbar.

**Einordnung:**

- Bei 10.000 Fitbit-Nutzern von 20 bis 69 Jahren lagen 90 % der Nachtwerte zwischen 11,8 und 19,2 Atemzügen/min, der Mittelwert bei 15,4 mit einer Standardabweichung von 2,35 (Natarajan 2021). Die Werte stammen aus Tief- oder Leichtschlaf ohne REM. Ein Wert über den ganzen Schlaf kann etwas höher liegen.
- Bei derselben Person schwankte der Wert von WHOOP von Nacht zu Nacht nur um etwa 0,5 Atemzüge/min (Miller 2020). Ein Anstieg kann deshalb ein nützlicher Hinweis sein, zum Beispiel auf einen Infekt der Atemwege. Ein Modell aus der Atemfrequenz erkannte in der Prüfung 37 % der Tage mit Covid und stufte 95 % der gesunden Tage richtig ein. Ob der Wert nach Natarajan ebenso wenig schwankt, ist nicht geprüft.
- Baseline: Median der Nächte von vor 21 bis vor 7 Tagen (Miller 2020). Die jüngsten Nächte bleiben außen vor, damit ein beginnender Infekt die Baseline nicht verschiebt. Miller wertete nur Tage aus, vor denen alle 21 Nächte einen Wert hatten. Fehlen Nächte, ist der Median eine eigene Abwandlung. Eine Mindestzahl gültiger Nächte ist noch festzulegen.

### 8.2 Kalorien (schwach)

Kein Armband misst den Energieverbrauch genau. In einer Prüfung von sieben Geräten blieb keins unter 20 % Fehler. Der Median des Fehlers lag je Gerät zwischen 27 und 93 %, je Tätigkeit über alle Geräte bei 31 bis 52 %, im Sitzen am höchsten (Shcherbina 2017, 60 Personen). Geprüft wurden die Werte der Hersteller, nicht die Formeln unten. Die App zeigt deshalb nur einen gerundeten Wert mit dem Hinweis, dass der Fehler oft 30 % und mehr beträgt.

**Ruheumsatz (Mifflin 1990, 498 gesunde Erwachsene von 19 bis 78 Jahren, normal- und übergewichtig):**

Mifflin schätzt den Ruheumsatz, gemessen in Ruhe mit indirekter Kalorimetrie, nicht den Grundumsatz im strengen Sinn. Für ruhige Minuten am Tag ist das die passendere Größe. Die Einstellungen nennen den Wert bisher „Grundumsatz“.

```
Männer:  10 × Gewicht(kg) + 6,25 × Größe(cm) − 5 × Alter + 5     kcal pro Tag
Frauen:  10 × Gewicht(kg) + 6,25 × Größe(cm) − 5 × Alter − 161   kcal pro Tag
```

**Verbrauch bei Belastung (Keytel 2005, 115 regelmäßig trainierende Personen von 18 bis 45 Jahren und 47 bis 120 kg, auf Laufband oder Fahrradergometer):**

```
Männer:  −55,0969 + 0,6309 × Puls + 0,1988 × Gewicht(kg) + 0,2017 × Alter   kJ pro Minute
Frauen:  −20,4022 + 0,4472 × Puls − 0,1263 × Gewicht(kg) + 0,074 × Alter    kJ pro Minute
```

- Geteilt durch 4,184 ergibt das kcal.
- Die Formel erklärt 73 % der Streuung und wurde nur bei gleichmäßiger Belastung von 57 bis 90 % des Maximalpulses bestimmt. Mit der VO2max als weiterer Größe war sie genauer, diesen Wert hat die App nicht. **In Ruhe ist sie falsch:** Bei Puls 50 ergibt sie für einen 80 kg schweren 40-Jährigen etwa null.
- Die App verwendet sie deshalb nur für Minuten ab der moderaten Zone und den Ruheumsatz für alle übrigen. Die moderate Zone beginnt je nach Ruhepuls bei etwa 55 bis 65 % des Maximalpulses, das passt ungefähr zur Untergrenze der Studie. Über 90 % des Maximalpulses und bei wechselnder Belastung ist die Formel nicht geprüft. Ob die App dort begrenzt, ist noch festzulegen.
- Ob der Wert nach Keytel den Ruheumsatz schon enthält, ist nicht geklärt. Der Abstract nennt ihn Verbrauch durch körperliche Aktivität, der Volltext ist gesperrt. Arbeiten, die die Formel anwenden, behandeln ihn teils als Gesamtverbrauch, teils addieren sie den Ruheumsatz. Die App addiert nicht. Das ist eine eigene Festlegung und vor der Umsetzung zu klären.

### 8.3 Puls-Erholung nach Belastung (schwach, nur als eigener Verlauf)

Als Risikomarker gilt ein Abfall von höchstens 12 Schlägen in der ersten Minute nach einem Belastungstest (Cole 1999, 2.428 Patienten). Der Grenzwert hängt vom Testablauf ab und lässt sich nicht auf den Alltag übertragen. Dass der Wert außerhalb eines genormten Tests nur mäßig wiederholbar ist, ist eine eigene Einschätzung, eine Quelle dazu wurde nicht gefunden. Die App zeigt ihn frühestens später und nur als eigenen Verlauf nach vergleichbaren Einheiten, ohne Bewertung.

### 8.4 SpO2 und Hauttemperatur

Rohwerte ohne bekannte Umrechnung. Sie werden nur gespeichert.

### 8.5 Profilangaben (eigene Festlegungen)

Die Einstellungen fragen Geschlecht, Geburtsjahr, Größe und Gewicht ab. Erholung, HRV und Schlaf nutzen diese Angaben nicht, dort zählt nur der Vergleich mit den eigenen Werten (Abschnitt 3.4).

| Angabe | Geht ein in | Formel |
|---|---|---|
| Alter | Maximalpuls, damit Zonen, Bewegungsminuten und Belastung. Ruheumsatz, später Verbrauch bei Belastung | Tanaka: 208 − 0,7 × Alter (5.1), Mifflin, Keytel (8.2) |
| Geschlecht | Gewichtung der Belastung, Ruheumsatz, später Verbrauch bei Belastung | Banister (5.3), Mifflin, Keytel (8.2) |
| Größe | Ruheumsatz | Mifflin (8.2) |
| Gewicht | Ruheumsatz, später Verbrauch bei Belastung | Mifflin, Keytel (8.2) |

- **Geburtsjahr statt Alter:** Das Alter ist Kalenderjahr minus Geburtsjahr und vor dem Geburtstag ein Jahr zu hoch. Das verschiebt den Maximalpuls um 0,7 Schläge/min und den Ruheumsatz um 5 kcal, beides weit unter dem Fehler der Formeln.
- **Keine Angabe beim Geschlecht:** Es gilt das Mittel der Ergebnisse für Frauen und Männer. Beim Ruheumsatz ist das ein Summand von −78 kcal, bei der Belastung das Mittel der beiden Gewichte nach Banister.
- **Fehlende Angaben:** Ein Wert, der eine fehlende Angabe braucht, wird nicht berechnet. Die App setzt keine Ersatzwerte ein, mit zwei Ausnahmen: dem Startwert 180 für den eigenen Maximalpuls ohne Geburtsjahr und dem Ruhepuls 60 für die angezeigte Grenze der moderaten Bewegung (beide unten).
- **Eigener Maximalpuls:** Ein von Hand eingetragener Wert ersetzt die Formel ganz, etwa aus einem Belastungstest. Er geht auch der Regel aus Abschnitt 5.1 vor, nach der sonst der höhere Wert aus Formel und gemessenem Höchstwert gilt. Beim Einschalten beginnt das Feld mit dem Wert aus dem Alter, ohne Geburtsjahr mit 180, dem Wert für 40 Jahre.
- **Ruhepuls in den Einstellungen:** Für die angezeigte Grenze der moderaten Bewegung nimmt die App 60 Schläge/min an, bis sie den Ruhepuls selbst misst. Danach gilt die Regel aus Abschnitt 5.1. Die 60 sind eine eigene Festlegung ohne Quelle. Im Wachen liegt der Ruhepuls meist höher: Peters 2021 maß sitzend im Mittel 67 bis 77 und liegend 61 bis 69 Schläge/min. Die angezeigte Grenze liegt dann eher zu tief, jeder Schlag Abweichung verschiebt sie um 0,6.
- **Grenzen der Eingabe:** Alter 10 bis 100 Jahre, Größe 100 bis 230 cm, Gewicht 30 bis 250 kg, Schlafziel 5 bis 12 Stunden in halben Stunden, Bewegung pro Woche 30 bis 600 Minuten in Zehnerschritten, eigener Maximalpuls 120 bis 230 Schläge/min. Voreingestellt sind 8 Stunden Schlaf (Abschnitt 4.5) und 150 Minuten Bewegung (Abschnitt 5.2).
- **Alter und Studien:** Die Eingabe reicht weiter als die Studien hinter den Formeln. Tanaka 2001 nahm nur gesunde Erwachsene ohne Herz-Kreislauf-Erkrankung, Nichtraucher ohne Medikamente, der Laborteil reichte von 18 bis 81 Jahren. Mifflin deckt 19 bis 78 Jahre ab, Keytel 18 bis 45. Unter 18 Jahren und über etwa 80 Jahren rechnet die App über den Bereich der Studien hinaus.
- **Speicherort:** `profil.json` im Ordner „Daten“ neben der Datenbank, nur auf dem iPhone und von Backups ausgenommen. Ein unbekannter Wert beim Geschlecht, etwa aus einer neueren Version, wird als „keine Angabe“ gelesen.

Umgesetzt in `ios/Packages/BandKit/Sources/BandKit/Profile.swift` (`Profile`, `ProfileEstimates`), getestet in `ProfileTests.swift`.

## 9. Prüfstatus der Quellen

Die Recherche vom 07.12.2026 hat jede Angabe einer von vier Stufen zugeordnet. Gesperrte Seiten (PubMed Central, Nature, MDPI) wurden über die offene Schnittstelle von Europe PMC gelesen. Der Gegencheck vom 20.12.2026 hat die Stufen nachgeführt und neue Quellen ergänzt (Abschnitt 9.8).

### 9.1 Im Volltext gelesen

- **Messung:** Miller 2022, Bellenger 2021 mit Korrektur, Dial 2025, Moghaddam 2025, Van Oost 2025, Peltola 2012, Shaffer & Ginsberg 2017, Shaffer 2020, Munoz 2015, Billman 2013, Herzig 2017, Voss 2015, Quer 2020, Miller 2020 (Atemfrequenz), Costa 2019, Mishica 2022, Morelli 2019
- **Schlaf:** van Hees 2015, van Hees 2018, Patterson 2023, Perez-Pozuelo 2022, Phillips 2017, Lunsford-Avery 2018, Windred 2024, Ohayon 2017, Watson 2015, Miller 2021, Schyvens 2025, Walch 2019, Birrer 2024, Ohayon 2004, Sansom 2023, Lee 2025, Hirshkowitz 2015, Kitamura 2016, Huang 2020, Cribb 2023, Fischer 2021, Radha 2019
- **Belastung:** WHO 2020 (Bull), Ekelund 2019, Warner 2025, Clemente 2025, Shaw 2020, Kasiak 2023, Gabbett 2016, Shcherbina 2017, Tanaka 2001, Garber 2011, Peters 2021, Arem 2015, Hellard 2006, Schumann 2025 (INTERLIVE), Fridolfsson 2023, Speed 2023, Matsuura 2019, Phillips 2025 (nicht begutachtet), Craven 2022, Frandsen 2025
- **Erholung:** Buchheit 2014, Nuuttila 2022 (Trainingsstudie), Nuuttila 2022 (Wiederholbarkeit), Vesterinen 2016, Mishra 2020, Manresa-Rocamora 2021, Carrasco-Poyatos 2020, Alavi 2022, Pietilä 2018, Leota 2025, Faust 2020, de Jager 2026, Natarajan 2021, Charlton 2016
- **Aktivierung:** Presby 2023, Martinez 2022, Rosenbach 2025, van de Ven 2024, Kim 2018, Castaldo 2015, Verkuil 2016, Brown 2020, Teisala 2014, Tutunji 2023

**Stichprobe:** Zwölf Kernangaben wurden zusätzlich direkt in den heruntergeladenen Volltexten nachgeschlagen und stimmen, darunter die Schritte des Schlaffenster-Verfahrens, die Regel für den Ruhepuls, die Grenze von ± 0,5 Standardabweichungen und die TRIMP-Konstanten.

### 9.2 Nur als Zusammenfassung (Abstract) gelesen

Miller 2020 (Schlaf), Berryhill 2020, Yin 2017, Van Dongen 2003, Boulos 2019, Beattie 2017, Fonseca 2017 und 2020, Plekhanova 2023, Nes 2013, Boudet 2002, Swain & Leutholtz 1997, Ferri Marini 2021, Gulati 2010, Stamatakis 2022, Wallace 2014, García-Ramos 2015, Manzi 2009, Lucia 2003, Stagno 2007, Impellizzeri 2020, Wang 2020, Foster 1998, Keytel 2005, Mifflin 1990, Cole 1999, Javaloyes 2019, Düking 2021, Doherty 2025, Schäfer & Vagedes 2013, Menghini 2019, Lipponen & Tarvainen 2019, Vaessen 2021, Siepe 2025, Pieper 2007 und 2010, Schwerdtfeger & Gerteis 2014, Stanley 2013, Waaler 1991, Myrtek 1999, Hall 2004, Brosschot 2007, Lopes 2023, Kong 2025, Dobrosielski 2021, Kiviniemi 2007 (Einzelheiten der Regel aus zweiter Hand bei Manresa-Rocamora 2021).

### 9.3 Aus zweiter Hand

Diese Angaben stammen nicht aus der Originalarbeit, sondern aus einer anderen Arbeit, die sie wörtlich zitiert. **Vor der Umsetzung im Code am Original prüfen.**

| Angabe | Original | gelesen in |
|---|---|---|
| TRIMP-Formel und Konstanten für Männer und Frauen | Banister 1991 (Buchkapitel). Ob die Vorfaktoren 0,64 und 0,86 dort stehen, ist offen, die Zweitquellen ordnen sie verschiedenen Arbeiten von Banister zu | Shaw 2020 |
| „2 Minuten moderat zählen wie 1 Minute intensiv“ | US-Leitlinie 2018 | Seite der CDC |
| Koeffizienten der Kalorienformel | Keytel 2005 | Chiu 2022 und Poulianiti 2019, übereinstimmend |
| Kleinste lohnende Veränderung als 0,5 × Variationskoeffizient | Plews 2012 | Dissertation von Plews (AUT 2013), Kapitel 3 |
| Zusammenhang des 7-Tage-Mittels mit der Leistung, Mindestzahl der Messungen | Plews 2014 | Dissertation von Plews, Kapitel 5 |
| Normalbereich ± 0,5 Standardabweichungen über 4 Wochen | Javaloyes 2019 | Manresa-Rocamora 2021 (Tabelle 2) |
| Konstanten der Artefakt-Erkennung (5,2 / 91 / 11) | Lipponen & Tarvainen 2019 | Kubios HRV User's Guide 3.5, Code von NeuroKit2 und systole |
| Schlafdauer „nicht empfohlen“ unter 6 und über 10 Stunden | Hirshkowitz 2015 | Mitteilung der National Sleep Foundation |
| Punktwerte nach Edwards, Gewichte nach Stagno | Edwards 1993, Stagno 2007 | Shaw 2020, Miguel 2021 |
| Mittelwert und Spanne der RMSSD in Studien | Nunan 2010 | Shaffer & Ginsberg 2017 |

### 9.4 Nicht geklärt

- Ob das Schlaffenster-Verfahren mit einer Lagemessung pro Sekunde funktioniert. Alle Studien nutzten 30 bis 100 Messungen pro Sekunde.
- Ob der Wert der Kalorienformel nach Keytel den Ruheumsatz schon enthält (Abschnitt 8.2).
- Eine Prüfung von Puls und HRV des WHOOP 4.0 im Schlaf gegen ein klinisches EKG wurde nicht gefunden. Den Puls am Tag prüfte Van Oost 2025 gegen ein EKG.
- Eine geprüfte Schwelle für „erhöhte Aktivierung“ am Tag wurde nicht gefunden.
- Ein geprüftes Verfahren für Schlafbedarf oder Schlafschuld aus Armbanddaten wurde nicht gefunden.
- Ein geprüftes Verfahren mit festen Regeln für Schlafphasen wurde nicht gefunden.

### 9.5 Mögliche Interessenkonflikte

- Presby 2023 wurde von Angestellten von WHOOP verfasst. Berryhill 2020 und Leota 2025 entstanden mit WHOOP.
- Miller 2020 bis 2022 und Bellenger 2021 stammen aus einem Labor, das von WHOOP gefördert wird. Miller 2020 (Atemfrequenz) haben zudem drei Angestellte von WHOOP mitverfasst, zwei davon Anteilseigner, und die Daten stammen aus dem System von WHOOP.
- Lipponen und Tarvainen sind Gründer von Kubios.
- Phillips 2025 stammt von Google und ist nicht begutachtet. Speed 2023 stammt ebenfalls von Google.

### 9.6 Übertragbarkeit

- Mehrere Studien prüfen ältere WHOOP-Generationen oder Geräte anderer Hersteller.
- Die Studien zur Trainingsbelastung und zur Steuerung nach HRV stammen überwiegend aus dem Leistungssport, einzelne mit Freizeitsportlern.
- Die Zusammenhänge mit Sterblichkeit und Erkrankungen sind Beobachtungen an großen Gruppen. Sie belegen keine Ursache und sagen nichts über den Einzelnen.

### 9.7 Korrekturen gegenüber der Fassung vom 06.12.2026

| Thema | vorher | jetzt |
|---|---|---|
| Genauigkeit von Puls und HRV | Bellenger 2021 zugeschrieben | stammt aus Miller 2022 (WHOOP 3.0, 53 Personen). Für das 4.0 gibt es Dial 2025 gegen Brustgurt |
| Schlaffenster nach van Hees 2018 | „Einschlafzeit im Mittel 31 bis 35 min daneben“ | das ist der mittlere absolute Fehler. Die mittlere Abweichung liegt bei 0 bis −20 min |
| Miller 2021 | Zeitschrift Sensors | Zeitschrift Biosensors, 6 Personen |
| Schlafeffizienz zu hoch | eigene Überschlagsrechnung, etwa 4 Punkte | gemessen: 4,1 Punkte zu hoch (Schyvens 2025, WHOOP 4.0). Lee 2025 findet über verschiedene Armbänder 4,7 Punkte Abweichung, ohne eindeutige Richtung |
| Regelmäßigkeit und Sterblichkeit | 20 bis 48 % niedrigeres Risiko | 20 bis 30 % voll bereinigt, 28 bis 48 % nur nach Alter, Geschlecht und Herkunft bereinigt |
| Tiefschlaf und Alter | −3 Prozentpunkte pro Jahrzehnt, REM −2 | Tiefschlaf etwa −2. Die 3 % betreffen die Schlafeffizienz. Boulos 2019 findet keinen gesicherten Effekt |
| Normalbereich der HRV | „kein belegter Schwellenwert gefunden“ | Mittelwert ± 0,5 Standardabweichungen über 28 Tage |
| Ruhepuls der Nacht | niedrigster 5-Minuten-Wert | Mittelwert der Nacht, dazu die Regel +3 / +4 Schläge/min |
| HRV der Nacht | Median der Fenster | Mittelwert der Fenster, ohne Gewichtung des Tiefschlafs |
| Kim 2018 | Metaanalyse | Übersichtsarbeit ohne gemeinsame Auswertung. Die Metaanalyse ist Castaldo 2015 |
| Rosenbach 2025 | kein Zusammenhang mit berichtetem Stress | kein Zusammenhang mit einem Fragebogen zum letzten Monat. Mit dem momentanen Stress hängt nur der Puls zusammen |
| van de Ven 2024 | Alltagsstudie | Laborstudie |
| Presby 2023 | Angestellte von WHOOP als Teilnehmer | 1.778 Nutzer, Angestellte als Autoren |
| Aktivierung | Puls und HRV gewichtet | der Puls trägt den Wert, HRV nur ergänzend |
| Ausblenden nach Training | 3 Stunden | 3,5 Stunden, Rest des Tages markiert. Die Ausblendzeit beruht nur auf mittleren und harten Läufen (Abschnitt 7.3) |
| Maximalpuls für Frauen | offen | dieselbe Formel. Gulati 2010 leitete aus Belastungstests an 5.437 beschwerdefreien Frauen 206 − 0,88 × Alter ab und empfiehlt eigene Werte für Frauen. Ob die Ausbelastung gesichert war, ist ohne Volltext offen. Die App bleibt bei Tanaka, das ist eine eigene Festlegung |
| Ruhepuls für die Zonen | nicht festgelegt | Ruhepuls im Wachen, eine eigene Festlegung. Welcher Wert der richtige Bezug ist, ist strittig (Abschnitt 5.1) |
| Kalorien | Stufe eingeschränkt | Stufe schwach, Formel nach Keytel nur bei Belastung |
| Manzi 2009 | Link führte zu einer anderen Arbeit | berichtigt |

### 9.8 Gegencheck vom 20.12.2026

Jede Aussage dieses Dokuments, die sich auf eine Quelle stützt, wurde noch einmal an der Quelle geprüft, wo möglich im Volltext. Das waren 525 Aussagen. Ergebnis vor den Korrekturen:

| Urteil | Anzahl |
|---|---|
| bestätigt | 343 |
| ungenau: Zahl stimmt, aber Gruppe, Messbedingung oder Kenngröße fehlt oder ist falsch benannt | 151 |
| abweichend: die Quelle sagt etwas anderes | 10 |
| nicht belegt: steht nicht in der genannten Quelle | 9 |
| nicht prüfbar: Quelle nicht zugänglich | 12 |

Die Funde sind in die Abschnitte 2 bis 9 eingearbeitet. Wo die App bewusst von einer Quelle abweicht, steht das als eigene Festlegung dabei. Was eine Entscheidung braucht, steht in [offene-funde.md](offene-funde.md).

**Wichtigste Korrekturen:**

| Thema | vorher | jetzt |
|---|---|---|
| Prüfungen des WHOOP (2.1) | geprüft wurden genau die Intervalle, die auch die App verwendet | geprüft wurden Werte der WHOOP-App oder vom Hersteller gelieferte Intervalle. Die Intervalle per Bluetooth und die eigene Rechnung hat keine Studie geprüft |
| Artefakte (3.1) | Verfahren nach Lipponen & Tarvainen, Grenze von 5 % aus Dial 2025 | die App entfernt auffällige Intervalle, Lipponen korrigiert sie. Die Grenze von 5 % je Fenster ist eine eigene Festlegung |
| Schlaffenster (4.2) | belegt | eingeschränkt, nur an Geräten mit 30 bis 100 Messungen pro Sekunde geprüft. Fehlende Schritte des Verfahrens ergänzt |
| Regelmäßigkeit (4.6) | SRI über alle Paare des Zeitraums | SRI über gültige Paare. Die Stufen nach Huang 2020 sind Auswertungsgruppen, die mittleren Stufen waren nicht signifikant |
| Maximalpuls (5.1) | eigene Höchstwerte ersetzen die Formel | nur, wenn sie höher liegen. Grenzen der Regel ergänzt |
| Nachtwerte (6.1) | belegt | eingeschränkt, die eigene Rechnung auf Daten des WHOOP 4.0 ist ungeprüft |
| Normalbereich der HRV (6.2) | Grenze aus Plews 2012 | Plews 2012 rechnet 0,5 × Variationskoeffizient. Die Form ± 0,5 Standardabweichungen über 4 Wochen stammt aus Vesterinen 2016 und Javaloyes 2019 |
| NightSignal (6.3) | Hinweis ab einer Nacht über +3 | Hinweis erst an zwei Nächten in Folge. Geprüft ist nur die Stufe Auffällig, und nur an Covid |
| Ausblenden nach Training (7.3) | beim Puls Mindestwerte | beim Puls kein Mindestwert, nach mittleren Läufen bis 4,5 Stunden. Nur Läufe untersucht |
| Verkuil 2016, Brown 2020 (7.3) | rechnen den Puls heraus | rechnen die HRV heraus, den Puls nur Myrtek |
| Hitze (7.4) | hebt den Puls (Alavi 2022) | steht nicht in der Quelle, gestrichen |
| Atemfrequenz (8.1) | höchster Ausschlag je Fenster, Median der Nacht | Spektren der Nacht mitteln, Hintergrund abziehen, Rauschschwelle 2,5, gültig 10 bis 26 Atemzüge/min |
| Kalorien (8.2) | „mittlere Fehler“, Grundumsatz, Keytel enthält ihn | Median des Fehlers, Ruheumsatz. Ob Keytel ihn enthält, ist offen |
| Fehler der Formel von Tanaka (9.4) | nicht geklärt | Tanaka 2001 nennt selbst etwa 10 Schläge/min |

**Grenzen des Gegenchecks:**

- Bezahlschranken wurden nicht umgangen. Die Quellen in Abschnitt 9.2 sind weiter nur als Zusammenfassung gelesen.
- Plews 2012 und 2014 wurden in der Fassung der Dissertation von Plews gelesen, nicht als Zeitschriftenartikel.
- Ohayon 2017 liegt nur als PDF ohne Textebene vor. Die Angaben daraus beruhen auf zwei übereinstimmenden Lesungen, nicht auf einer Textsuche.
- Nicht prüfbar blieben unter anderem die Vorfaktoren der TRIMP-Formel im Buchkapitel Banister 1991, ob Keytel den Ruheumsatz enthält, Myrtek 1999 im Volltext und die Wiederholbarkeit der Puls-Erholung (Abschnitt 8.3).

## 10. Quellen

Die Links führen über die DOI zur Seite des Verlags. Viele Arbeiten sind dort frei lesbar, einige nur als Zusammenfassung.

### Messung und Vorverarbeitung

- Miller et al. 2022, Sensors: [sechs Armbänder gegen Schlaflabor und EKG, darunter WHOOP 3.0](https://doi.org/10.3390/s22166317)
- Bellenger et al. 2021, Sensors: [WHOOP 2.0 gegen EKG](https://doi.org/10.3390/s21103571), [Korrektur](https://doi.org/10.3390/s22083090)
- Dial et al. 2025, Physiological Reports: [WHOOP 4.0 gegen Brustgurt über 288 Nächte](https://doi.org/10.14814/phy2.70527)
- Moghaddam et al. 2025, Sensors: [Pulsgenauigkeit des WHOOP 4.0 an Handgelenk und Oberarm](https://doi.org/10.3390/s26010176)
- Van Oost et al. 2025, Sensors: [Pulsgenauigkeit bei Haltungswechseln](https://doi.org/10.3390/s25206319)
- Schäfer & Vagedes 2013: [Pulsvariabilität als Ersatz für HRV](https://doi.org/10.1016/j.ijcard.2012.03.119)
- Menghini et al. 2019: [Genauigkeit eines Armbands unter verschiedenen Bedingungen](https://doi.org/10.1111/psyp.13441)
- Lipponen & Tarvainen 2019: [Artefaktkorrektur für RR-Intervalle](https://doi.org/10.1080/03091902.2019.1640306)
- Peltola 2012: [Umgang mit Artefakten in der HRV-Analyse](https://doi.org/10.3389/fphys.2012.00148)
- Shaffer & Ginsberg 2017: [Übersicht über HRV-Maße und Normwerte](https://doi.org/10.3389/fpubh.2017.00258)
- Shaffer et al. 2020: [sehr kurze HRV-Messungen, kritische Übersicht](https://doi.org/10.3389/fnins.2020.594880)
- Munoz et al. 2015, PLoS One: [RMSSD aus kurzen Aufzeichnungen](https://doi.org/10.1371/journal.pone.0138921)
- Morelli et al. 2019, Sensors: [fehlende RR-Intervalle auffüllen oder belassen](https://doi.org/10.3390/s19143163)
- Quigley et al. 2024, Psychophysiology: [Leitlinie zu Puls- und HRV-Studien, Teil 1](https://doi.org/10.1111/psyp.14604)
- Carter et al. 2026, American Journal of Physiology: [Leitlinie zu HRV in der Herz-Kreislauf-Forschung](https://doi.org/10.1152/ajpheart.00041.2026)
- Billman 2013: [warum LF/HF das Nervensystem nicht abbildet](https://doi.org/10.3389/fphys.2013.00026)
- Herzig et al. 2017: [Wiederholbarkeit der HRV im Schlaf](https://doi.org/10.3389/fphys.2017.01100)
- Quer et al. 2020, PLoS One: [Ruhepuls bei 92.457 Erwachsenen](https://doi.org/10.1371/journal.pone.0227709)
- Voss et al. 2015, PLoS One: [HRV nach Alter und Geschlecht](https://doi.org/10.1371/journal.pone.0118308)
- Nunan et al. 2010: Übersicht über Normwerte kurzer HRV-Messungen, zitiert nach Shaffer & Ginsberg 2017
- Miller et al. 2020, PLoS One: [Atemfrequenz und Covid bei WHOOP-Nutzern, mit Streuung der Nachtwerte](https://doi.org/10.1371/journal.pone.0243693)
- Costa et al. 2019, PLoS One: [Streuung der nächtlichen HRV](https://doi.org/10.1371/journal.pone.0218635)
- Mishica et al. 2022, PLoS One: [Nacht- und Morgenwerte der HRV im Vergleich](https://doi.org/10.1371/journal.pone.0262333)

### Schlaf

- van Hees et al. 2015, PLoS One: [Schlaf über den Armwinkel](https://doi.org/10.1371/journal.pone.0142533)
- van Hees et al. 2018, Scientific Reports: [Schlaffenster ohne Schlaftagebuch](https://doi.org/10.1038/s41598-018-31266-z)
- Patterson et al. 2023: [Nachprüfung von Schlafverfahren, 40 Jahre Aktigrafie](https://doi.org/10.1038/s41746-023-00802-1)
- Perez-Pozuelo et al. 2022, Scientific Reports: [Schlaffenster aus dem Puls](https://doi.org/10.1038/s41598-022-11792-7)
- Sansom et al. 2023, Sleep Advances: [GGIR gegen Schlaflabor in der Bevölkerung](https://doi.org/10.1093/sleepadvances/zpad028)
- Plekhanova et al. 2023, Journal of Sleep Research: [GGIR an drei Gerätemarken gegen Schlaflabor](https://doi.org/10.1111/jsr.13760)
- Miller et al. 2020, Journal of Sports Sciences: [WHOOP gegen Schlaflabor](https://doi.org/10.1080/02640414.2020.1797448)
- Miller et al. 2021, Biosensors: [WHOOP automatisch und manuell](https://doi.org/10.3390/bios11060185)
- Schyvens et al. 2025, Sleep Advances: [sechs Armbänder, darunter WHOOP 4.0](https://doi.org/10.1093/sleepadvances/zpaf021)
- Berryhill et al. 2020, JCSM: [WHOOP gegen Schlaflabor, mit Atemfrequenz](https://doi.org/10.5664/jcsm.8356)
- Lee et al. 2025, JCSM 21(3):573: Metaanalyse zu Armbändern gegen Schlaflabor
- Hirshkowitz et al. 2015, Sleep Health: [Empfehlungen zur Schlafdauer](https://doi.org/10.1016/j.sleh.2014.12.010)
- Ohayon et al. 2017, Sleep Health: [Empfehlungen zur Schlafqualität](https://doi.org/10.1016/j.sleh.2016.11.006)
- Watson et al. 2015, Sleep: [Konsens von AASM und Sleep Research Society](https://doi.org/10.5665/sleep.4716)
- Yin et al. 2017, JAHA: [Schlafdauer und Sterblichkeit, Metaanalyse](https://doi.org/10.1161/JAHA.117.005947)
- Van Dongen et al. 2003, Sleep: [Kosten von Schlafmangel](https://www.med.upenn.edu/uep/assets/user-content/documents/VanDongen2003CumulativeCost.pdf)
- Kitamura et al. 2016, Scientific Reports: [individueller Schlafbedarf im Labor](https://doi.org/10.1038/srep35812)
- Phillips et al. 2017, Scientific Reports: [Sleep Regularity Index](https://doi.org/10.1038/s41598-017-03171-4)
- Lunsford-Avery et al. 2018, Scientific Reports: [Formel des Sleep Regularity Index](https://doi.org/10.1038/s41598-018-32402-5)
- Windred et al. 2024, Sleep: [Regelmäßigkeit und Sterblichkeit](https://doi.org/10.1093/sleep/zsad253)
- Cribb et al. 2023, eLife: [Regelmäßigkeit und Sterblichkeit, andere Auswertung derselben Kohorte](https://doi.org/10.7554/eLife.88359)
- Huang et al. 2020, JACC: [Streuung der Schlafzeiten und Herz-Kreislauf-Ereignisse](https://doi.org/10.1016/j.jacc.2019.12.054)
- Fischer et al. 2021, Sleep: [Vergleich von Maßen der Regelmäßigkeit](https://doi.org/10.1093/sleep/zsab103)
- Walch et al. 2019, Sleep: [Schlafphasen aus Puls und Bewegung](https://doi.org/10.1093/sleep/zsz180), [Datensatz auf PhysioNet](https://physionet.org/content/sleep-accel/1.0.0/)
- Birrer et al. 2024: [Übersicht zur Schlafphasen-Erkennung mit Armbändern](https://doi.org/10.1038/s41746-024-01016-9)
- Beattie 2017, Fonseca 2017 und 2020: Modelle zur Phasenerkennung, nur als Zusammenfassung gelesen
- Radha 2019: Modell zur Phasenerkennung
- Ohayon et al. 2004, Sleep: [Schlafwerte über die Lebensspanne](https://doi.org/10.1093/sleep/27.7.1255)
- Boulos et al. 2019, Lancet Respiratory Medicine 7(6):533: Normwerte aus dem Schlaflabor

### Belastung

- Shaw et al. 2020: [Trainingslast-Verfahren im Vergleich, mit TRIMP-Formel](https://doi.org/10.3389/fphys.2020.00480)
- Haddad et al. 2017: [Übersicht zu Belastungsmaßen](https://doi.org/10.3389/fnins.2017.00612)
- García-Ramos et al. 2015: [TRIMP summiert und aus dem Mittelwert](https://doi.org/10.1080/17461391.2014.922621)
- Phillips et al. 2025, nicht begutachtet: [Belastung über den ganzen Tag](https://arxiv.org/abs/2508.11613)
- Clemente et al. 2025, Sports Medicine Open: [Metaanalyse zur Trainingslast im Teamsport](https://doi.org/10.1186/s40798-025-00952-4)
- Wallace et al. 2014: [Wiederholgenauigkeit von Trainingslast-Maßen](https://doi.org/10.1519/JSC.0000000000000416)
- Lucia et al. 2003: [Zonen nach Atemschwellen](https://doi.org/10.1249/01.MSS.0000064999.82036.B4)
- Stagno et al. 2007: [TRIMP für Teamsport](https://doi.org/10.1080/02640410600811817)
- Manzi et al. 2009: [individuelles TRIMP](https://doi.org/10.1249/MSS.0b013e3181a6a959)
- Garber et al. 2011, ACSM: [Positionspapier zu Umfang und Intensität](https://doi.org/10.1249/MSS.0b013e318213fefb)
- Swain & Leutholtz 1997: [Herzfrequenzreserve und Sauerstoffreserve](https://pubmed.ncbi.nlm.nih.gov/9139182/)
- Peters et al. 2021: [welcher Ruhepuls für die Zonen](https://doi.org/10.3390/ijerph182211773)
- Warner et al. 2025, Digital Health: [Aktivitätsminuten nach Herzfrequenzreserve gegen Atemgasmessung](https://doi.org/10.1177/20552076251326225)
- Tanaka et al. 2001, JACC: [Maximalpuls nach Alter](https://doi.org/10.1016/S0735-1097(00)01054-8)
- Nes et al. 2013: [Maximalpuls bei 3.320 Gesunden](https://doi.org/10.1111/j.1600-0838.2012.01445.x)
- Kasiak et al. 2023, Journal of Clinical Medicine: [Nachprüfung der Maximalpuls-Formeln](https://europepmc.org/article/PMC/PMC10146295)
- Boudet et al. 2002: [Maximalpuls in Labor, Feld und Wettkampf](https://doi.org/10.1055/s-2002-29081)
- Gulati et al. 2010, Circulation: [Maximalpuls von Frauen im Belastungstest](https://doi.org/10.1161/CIRCULATIONAHA.110.939249)
- Schumann et al. 2025, Sports Medicine: [INTERLIVE, Puls aus dem Alltag zur Messung der Aktivität](https://doi.org/10.1007/s40279-024-02159-1)
- Ferri Marini et al. 2021, MSSE: [Herzfrequenzreserve und Sauerstoffreserve sind nicht gleichwertig](https://doi.org/10.1249/MSS.0000000000002434)
- Fridolfsson et al. 2023, BMC Public Health: [absolute gegen relative Intensität](https://doi.org/10.1186/s12889-023-17281-4)
- Speed et al. 2023, PLOS Digital Health: [Ruhepuls im Tagesverlauf](https://doi.org/10.1371/journal.pdig.0000236)
- Matsuura et al. 2019, BMC Sports Science, Medicine and Rehabilitation: [Ruhepuls im Schlaf für die Herzfrequenzreserve](https://doi.org/10.1186/s13102-019-0140-x)
- US-Leitlinie 2018: [Physical Activity Guidelines for Americans, 2. Auflage](https://odphp.health.gov/sites/default/files/2019-09/Physical_Activity_Guidelines_2nd_edition.pdf)
- Bull et al. 2020, BJSM: [Bewegungsempfehlungen der WHO](https://doi.org/10.1136/bjsports-2020-102955)
- Arem et al. 2015, JAMA Internal Medicine: [Bewegung und Sterblichkeit](https://doi.org/10.1001/jamainternmed.2015.0533)
- Ekelund et al. 2019, BMJ: [gemessene Bewegung und Sterblichkeit](https://doi.org/10.1136/bmj.l4570)
- Stamatakis et al. 2022, Nature Medicine: [kurze intensive Phasen im Alltag](https://doi.org/10.1038/s41591-022-02100-x)
- Gabbett 2016, BJSM: [Verhältnis von akuter zu chronischer Last](https://doi.org/10.1136/bjsports-2015-095788)
- Impellizzeri et al. 2020: [Kritik daran](https://doi.org/10.1123/ijspp.2019-0864)
- Craven et al. 2022, Sports Medicine: [Akuter Schlafverlust und körperliche Leistung, Metaanalyse](https://doi.org/10.1007/s40279-022-01706-y)
- Lopes et al. 2023, European Journal of Sport Science: [Schlafmangel und Ausdauerleistung](https://doi.org/10.1080/17461391.2022.2155583)
- Kong et al. 2025, Frontiers in Physiology: [Schlafmangel und Belastungsempfinden](https://doi.org/10.3389/fphys.2025.1544286)
- Dobrosielski et al. 2021, Sports Medicine: [Schlaf und Verletzungen bei Erwachsenen](https://doi.org/10.1007/s40279-020-01416-3)
- Frandsen et al. 2025, BJSM: [Sprünge in der Laufstrecke und Verletzungen](https://doi.org/10.1136/bjsports-2024-109380)
- Wang et al. 2020, Sports Medicine: [weitere Kritik](https://doi.org/10.1007/s40279-020-01280-1)
- Foster 1998: [Monotonie und Strain](https://pubmed.ncbi.nlm.nih.gov/9662690/)
- Hellard et al. 2006: [Grenzen des Fitness-Ermüdungs-Modells](https://doi.org/10.1080/02640410500244697)
- Frey et al. 2026, Frontiers in Sports and Active Living: WHOOP Strain und Belastungsempfinden

### Erholung

- Plews et al. 2012: [HRV bei Ausdauersportlern, Normalbereich](https://doi.org/10.1007/s00421-012-2354-4)
- Plews et al. 2014: Mindestzahl an Messungen pro Woche, gelesen in der Dissertation
- Plews 2013, Dissertation AUT: [HRV in der Trainingssteuerung, Kapitel 3 = Plews 2012, Kapitel 5 = Plews 2014](https://openrepository.aut.ac.nz/server/api/core/bitstreams/f5413184-69e4-4dc5-ab76-a36c864a3d67/content)
- Buchheit 2014: [Trainingszustand über Pulsmaße beurteilen](https://doi.org/10.3389/fphys.2014.00073)
- Nuuttila et al. 2022, IJSPP: [Wiederholbarkeit von Nachtpuls und Nacht-HRV](https://doi.org/10.1123/ijspp.2022-0145)
- Nuuttila et al. 2022, MSSE: [Training nach nächtlicher HRV vom Handgelenk](https://doi.org/10.1249/mss.0000000000002968)
- Carrasco-Poyatos et al. 2020: [Studienprotokoll mit der Regel ± 0,5 Standardabweichungen](https://doi.org/10.3390/ijerph17155465)
- Manresa-Rocamora et al. 2021: [Metaanalyse zu HRV-gesteuertem Training](https://doi.org/10.3390/ijerph181910299)
- Vesterinen et al. 2016, MSSE: [Ausdauertraining nach HRV steuern](https://doi.org/10.1249/MSS.0000000000000910)
- Javaloyes et al. 2019, IJSPP: [Training nach HRV im Radsport](https://doi.org/10.1123/ijspp.2018-0122)
- Kiviniemi et al. 2007, EJAP: [Training nach HRV, erste Studie](https://doi.org/10.1007/s00421-007-0552-2)
- Düking et al. 2021: [zweite Metaanalyse](https://doi.org/10.1016/j.jsams.2021.04.012)
- Alavi et al. 2022, Nature Medicine: [Ruhepuls-Regel „NightSignal“](https://doi.org/10.1038/s41591-021-01593-2)
- Mishra et al. 2020, Nature Biomedical Engineering: [Infekte vor den Symptomen erkennen](https://doi.org/10.1038/s41551-020-00640-6)
- Doherty et al. 2025: [Übersicht zu zusammengesetzten Scores](https://doi.org/10.1515/teb-2025-0001)
- Pietilä et al. 2018, JMIR Mental Health: [Alkohol und Nachtwerte](https://doi.org/10.2196/mental.9519)
- Leota et al. 2025, Nature Communications: [spätes Training und Nachtwerte](https://doi.org/10.1038/s41467-025-58271-x)
- Faust et al. 2020: [Abweichung der Schlafenszeit und Ruhepuls](https://doi.org/10.1038/s41746-020-0250-6)
- de Jager et al. 2026, Sports Medicine: [HRV im Zyklus](https://doi.org/10.1007/s40279-025-02388-y)

### Aktivierung und Stress

- Castaldo et al. 2015: [Metaanalyse zu HRV unter mentaler Belastung](https://doi.org/10.1016/j.bspc.2015.02.012)
- Kim et al. 2018: [Stress und HRV, Übersicht](https://doi.org/10.30773/pi.2017.08.17)
- Martinez et al. 2022, JMIR Human Factors: [HRV und berichteter Stress im Alltag](https://doi.org/10.2196/33754)
- Vaessen et al. 2021, PLoS One: [Übersicht über Alltagsstudien](https://doi.org/10.1371/journal.pone.0259557)
- Siepe et al. 2025: [gemessener und berichteter Stress über 3 Monate](https://doi.org/10.1037/abn0001013)
- Rosenbach et al. 2025, Stress and Health: [Garmin-Stress-Score](https://doi.org/10.1002/smi.70125)
- van de Ven et al. 2024, Psychophysiology: [Puls um Bewegung bereinigen](https://doi.org/10.1111/psyp.14721)
- Pieper et al. [2007](https://doi.org/10.1097/psy.0b013e31815a9230) und [2010](https://doi.org/10.1097/psy.0b013e3181dbc0e9): Grübeln, Belastung und Puls im Alltag
- Presby et al. 2023, PLoS One: [Puls und HRV rund um Belastungen bei WHOOP-Nutzern](https://doi.org/10.1371/journal.pone.0285332)
- Schwerdtfeger & Gerteis 2014: [positive Stimmung und HRV](https://doi.org/10.1037/hea0000079)
- Tutunji et al. 2023: [Aktivierung in einer Prüfungswoche](https://doi.org/10.2196/39995)
- Teisala et al. 2014: [Beschreibung des Firstbeat-Verfahrens](https://doi.org/10.1186/1745-6673-9-16)
- Stanley et al. 2013, Sports Medicine: [Erholung der HRV nach Belastung](https://doi.org/10.1007/s40279-013-0083-4)
- Verkuil et al. 2016: [HRV-Abfall ohne Bewegung](https://doi.org/10.1007/s12160-016-9795-7)
- Brown et al. 2020: [Variante ohne Eichung](https://doi.org/10.3389/fnins.2020.564123)
- Waaler et al. 1991: [Herzleistung nach dem Essen](https://doi.org/10.1111/j.1748-1716.1991.tb09125.x)
- Myrtek et al. 1999, Applied Ergonomics: Puls ohne Bewegung im Tagesverlauf
- Hall et al. 2004: [Belastung vor dem Schlaf und HRV](https://doi.org/10.1097/01.psy.0000106884.58744.09)
- Brosschot et al. 2007: [Grübeln wirkt in die Nacht](https://doi.org/10.1016/j.ijpsycho.2006.07.016)

### Weitere Werte

- Natarajan et al. 2021: [Atemfrequenz im Schlaf aus dem Pulssignal](https://doi.org/10.1038/s41746-021-00493-6)
- Charlton et al. 2016: [Vergleich von Verfahren zur Atemfrequenz](https://doi.org/10.1088/0967-3334/37/4/610)
- Keytel et al. 2005: [Kalorien aus dem Puls](https://doi.org/10.1080/02640410470001730089)
- Mifflin et al. 1990: [Ruheumsatz](https://doi.org/10.1093/ajcn/51.2.241)
- Shcherbina et al. 2017: [Genauigkeit von Armbändern bei Puls und Kalorien](https://doi.org/10.3390/jpm7020003)
- Cole et al. 1999, NEJM: [Puls-Erholung nach Belastung](https://doi.org/10.1056/NEJM199910283411804)

### Software und Handbücher

- Kubios: [HRV User's Guide, Beschreibung der Artefakt-Erkennung](https://www.kubios.com/downloads/Kubios_HRV_Users_Guide.pdf)
- NeuroKit2: [Umsetzung der Artefakt-Erkennung](https://github.com/neuropsychology/NeuroKit/blob/master/neurokit2/signal/signal_fixpeaks.py)
- systole: [Umsetzung der Artefakt-Erkennung](https://github.com/embodied-computation-group/systole/blob/master/systole/detection.py)
- GGIR, Dokumentation: [Schlaffenster und seine Fehlbilder](https://wadpac.github.io/GGIR/articles/chapter9_SleepFundamentalsGuiders.html)
- GGIR, Code: [Begrenzung der Schwelle auf 0,13 bis 0,50°](https://github.com/wadpac/GGIR/blob/master/R/HASPT.R)

### Angaben von WHOOP

- [Schlaf-Kennzahlen](https://whoop.com/thelocker/everything-to-know-about-sleep)
- [So funktioniert Strain](https://www.whoop.com/us/en/thelocker/how-does-whoop-strain-work-101/)
- [So funktioniert Recovery](https://whoop.com/thelocker/how-does-whoop-recovery-work-101)
- [Stress Monitor](https://www.whoop.com/ca/en/thelocker/introducing-stress-monitor-a-new-way-to-monitor-manage-stress/)
- [Belastungsziel „Strain Target“ im App Store](https://apps.apple.com/us/app/id933944389)
