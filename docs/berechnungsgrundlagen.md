# Berechnungsgrundlagen

Stand 19.12.2026. Dieses Dokument hält fest, welche Werte die App aus den Daten des WHOOP 4.0 berechnet, auf welcher wissenschaftlichen Grundlage das geschieht und wie die Werte dargestellt werden. Es ist das Ergebnis einer Literaturrecherche, noch nicht von eigenem Code. Gerechnet wird erst, wenn echte Tagesdaten vom eigenen Armband vorliegen.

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

Die Herzschläge erkennt die Firmware von WHOOP. Geprüft wurden genau die Intervalle, die auch die App verwendet:

| Studie | Gerät und Vergleich | Puls | HRV (RMSSD) |
|---|---|---|---|
| Miller 2022, 53 Personen, eine Nacht | WHOOP 3.0 gegen EKG im Schlaflabor | im Mittel 0,3 Schläge/min zu niedrig, einzelne Nächte −2,3 bis +1,6 | im Mittel 4,5 ms zu niedrig, einzelne Nächte ±7,6 ms um diesen Wert |
| Bellenger 2021, 6 Personen | WHOOP 2.0 gegen EKG | Abweichung höchstens 0,2 Schläge/min | Abweichung 1,3 bis 4,9 ms |
| Dial 2025, 13 Personen, 288 Nächte zu Hause | WHOOP 4.0 gegen Brustgurt (Polar H10) | im Mittel 1,4 Schläge/min zu niedrig | im Mittel 0,8 ms zu niedrig, einzelne Nächte −12,5 bis +10,9 ms, mittlerer Fehler 8 % |

- Für das WHOOP 4.0 gibt es eine Prüfung gegen einen Brustgurt, aber keine gegen ein klinisches EKG.
- Die Studien von Miller und Bellenger stammen aus einem Labor, das von WHOOP gefördert wird.

### 2.2 Genauigkeit bei Bewegung (eingeschränkt)

| Studie | Bedingung | Mittlerer Fehler des Pulses |
|---|---|---|
| Moghaddam 2025, 28 Personen, WHOOP 4.0 gegen Brustgurt | Ruhe | Handgelenk 2,9 %, Oberarm 2,5 % |
| | Laufband mit steigender Last | Handgelenk 6,0 %, Oberarm 1,9 % |
| | Burpees | Handgelenk 17,2 %, Oberarm 12,1 % |
| Van Oost 2025, 24 Personen, WHOOP 4.0 gegen EKG | Sitzen, Stehen, Gehen mit Wechseln | 11,6 % je Sekunde, 10,0 % über 60 Sekunden. Einzelwerte bis ±34 Schläge/min daneben |

**Folgen für die App:**

- Sekundenwerte des Pulses werden nie einzeln bewertet. Belastung und Zonen rechnen mit dem Median je Minute.
- Am Oberarm misst das Armband bei Bewegung deutlich genauer. Die App weist beim Training darauf hin.
- Bei Übungen mit starker Armbewegung ist der Puls unzuverlässig.

### 2.3 HRV nur in Ruhe

Die aus dem Pulssignal abgeleitete Variabilität stimmt in Ruhe ausreichend mit dem EKG überein, bei Bewegung und manchen mentalen Belastungen oft nicht mehr (Schäfer & Vagedes 2013. Menghini 2019). **HRV wird nur im Schlaf und ergänzend in bewegungslosen Fenstern ausgewertet.**

### 2.4 Weitere Grenzen

- **Ladezeit:** Am Ladegerät zeichnet das Armband nichts auf, und der erste Datensatz danach hat Puls 0 (eigener Test).
- **Abgelegt:** Auch abgelegt zeichnet das Armband nichts auf. Es entsteht eine Lücke, kein Abschnitt mit Puls 0 (Feld-Check).
- **Ohne gültige Uhrzeit:** keine Aufzeichnung, etwa nach leerem Akku, bis die App beim nächsten Verbinden die Uhr stellt. Das klappt seit dem 19.12. mit SET_CLOCK in 9 Bytes (Feld-Check, siehe [protokoll.md](protokoll.md#uhrzeit-des-armbands)).

## 3. Vorverarbeitung

### 3.1 RR-Intervalle bereinigen (eingeschränkt)

Fehlende, doppelte oder falsch erkannte Schläge verfälschen die HRV stark. In der Prüfung des WHOOP gegen EKG waren ungefilterte Intervalle deutlich schlechter als gefilterte (Bellenger 2021).

- **Stufe 1, grob:** Intervalle außerhalb von 300 bis 2000 ms verwerfen. Eigene Festlegung.
- **Stufe 2:** Verfahren nach Lipponen & Tarvainen (2019).
  - Es bildet zwei Hilfsreihen: die Differenz aufeinanderfolgender Intervalle und die Abweichung jedes Intervalls vom Median der 11 umliegenden.
  - Beide werden an einer mitlaufenden Schwelle gemessen: 5,2 × die halbe Spanne zwischen dem unteren und oberen Viertel der Werte, berechnet über die 91 umliegenden Schläge.
  - Feste Regeln ordnen jeden auffälligen Schlag einer Art zu: Extraschlag, fehlender Schlag, zusätzlich erkannter Schlag, zu langes oder zu kurzes Intervall.
  - Berichtete Güte: simulierte fehlende und zusätzliche Schläge zu 100 % erkannt, echte Extraschläge zu 97 % bei 99,9 % richtig belassenen normalen Schlägen.
  - Die Autoren sind Gründer von Kubios.
- **Umgang mit auffälligen Intervallen:** Sie werden entfernt. Über die entstandene Lücke hinweg wird keine Differenz gebildet. Eigene Festlegung.
- **Fenster verwerfen:** Ein 5-Minuten-Fenster wird nicht ausgewertet, wenn mehr als 5 % der Schläge auffällig sind. Die Grenze stammt aus Dial 2025. Einen Standard gibt es nicht, üblich sind Grenzen zwischen 1 und 30 % (Peltola 2012).

**Vorbehalt:** Die Veröffentlichung von Lipponen & Tarvainen ist nicht frei zugänglich. Die Zahlen 5,2, 91 und 11 stammen aus frei verfügbaren Beschreibungen des Verfahrens und sind vor der Umsetzung am Originaltext zu prüfen. Umgesetzt wird das Verfahren eigenständig.

### 3.2 HRV als RMSSD (belegt)

```
RMSSD = Wurzel( Mittelwert( (RR[i+1] − RR[i])² ) )
```

- RMSSD bildet die Aktivität des Parasympathikus ab und ist in kurzen Fenstern stabil.
- **Fensterlänge:** 5 Minuten, das ist der übliche Mindestwert. 2 Minuten liefern praktisch dasselbe Ergebnis (r = 0,99, Munoz 2015, 3.387 Personen), 1 Minute gilt bei sauberer Bereinigung als ausreichend (Shaffer 2020).
- **Logarithmus:** Für Vergleiche über Tage wird der natürliche Logarithmus (lnRMSSD) verwendet. Er macht die Verteilung annähernd normal und den Messfehler gleichmäßiger.
- **Keine Frequenzmaße:** Das Verhältnis LF/HF hängt von der Atmung ab und bildet das Nervensystem nicht verlässlich ab (Billman 2013). Im Schlaf ist es schlecht wiederholbar (Herzig 2017).

### 3.3 Bewegungslose Fenster (eingeschränkt)

Ein Fenster gilt als bewegungslos, wenn sich die Lage des Armbands darin nicht nennenswert ändert und der Hautkontakt durchgehend besteht. Das Vorgehen folgt Presby 2023: Fenster von 5 Minuten, alle 30 Sekunden weitergeschoben, nur ohne Bewegung im Beschleunigungssensor. Die Schwelle für „keine Bewegung“ ist eine eigene Festlegung und wird an echten Daten bestimmt.

### 3.4 Eigene Baseline (belegt)

Ruhepuls, HRV und Aktivierung werden immer gegen den eigenen Normalbereich gestellt.

**Warum:**

- In einer Auswertung von 92.457 Erwachsenen liegt der normale Ruhepuls je nach Person zwischen 40 und 109 Schlägen/min. Alter, Geschlecht, BMI und Schlafdauer erklären davon höchstens 10 %. Bei derselben Person schwankt er von Woche zu Woche im Mittel nur um 3 Schläge/min (Quer 2020).
- Für die HRV gilt dasselbe: Der Mittelwert in Studien liegt bei 42 ms, die Spanne zwischen den Studien bei 19 bis 75 ms (Nunan 2010), und sie sinkt mit dem Alter auf etwa die Hälfte (Voss 2015).

**Wie stark die eigenen Werte von Nacht zu Nacht streuen:**

| Wert | Streuung bei derselben Person | Quelle |
|---|---|---|
| Ruhepuls im Schlaf | etwa 4 bis 5 Schläge/min, rund 4 bis 9 % | Miller 2020 (WHOOP-Nutzer), Mishica 2022 |
| RMSSD im Schlaf | rund 10 bis 12 % über die ganze Nacht, in Millisekunden bis 27 % | Mishica 2022, Miller 2020 |
| lnRMSSD im Schlaf | etwa 6 %, je nach Person 3 bis 12 % | Costa 2019 |
| Atemfrequenz im Schlaf | etwa 0,5 Atemzüge/min, rund 3 % | Miller 2020 |

Eine einzelne Nacht sagt deshalb wenig. Bewertet werden Mittelwerte über mehrere Nächte (Abschnitt 6).

**Zeitraum:**

- 28 Tage, einstellbar. Diesen Zeitraum nutzen die Studien, auf die sich die Berechnungen stützen (Presby 2023, Nuuttila 2022, Vesterinen 2016, Javaloyes 2019). Ein veröffentlichter Vergleich von 14 und 28 Tagen wurde nicht gefunden. WHOOP nutzt für den Stress nach eigenen Angaben 14 Tage.
- **Anlaufzeit:** Der Ruhepuls hat bei über 80 % der Personen nach 7 Nächten eine stabile Baseline (Alavi 2022). Für die HRV zeigt die App die Einordnung ab 14 Nächten als vorläufig. Das ist eine eigene Festlegung.

### 3.5 Puls je Minute und über den Tag (eigene Festlegung)

Grundlage aller Pulswerte ist der Minutenwert, nie die einzelne Sekunde (Abschnitt 2.2).

- **Sekundenwerte:** Nach jedem Sync liest die App den Puls jedes Datensatzes aus den gespeicherten Originalpaketen und legt ihn je Sekunde ab. Puls 0 wird nicht übernommen, ebenso Datensätze einer anderen Formatversion als 24. Version 25 trägt an dieser Stelle keinen Puls (siehe [protokoll.md](protokoll.md)). Liefert das Armband eine Sekunde doppelt, gilt der zuletzt gelesene Wert.
- **Minutenwert:** Median der Sekunden einer Minute. Eine Minute zählt nur mit mindestens 20 Sekunden Daten. Weniger reicht nicht, um einzelne Ausreißer abzufangen. Die Zahl 20 ist eine eigene Festlegung.
- **Stundenwert** im Diagramm „Puls heute“: Mittel der Minutenwerte der Stunde. Stunden ohne Minutenwert bleiben eine Lücke.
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

### 4.2 Schlaf erkennen (belegt, mit den Daten des Armbands noch zu prüfen)

Verwendet werden zwei veröffentlichte Verfahren mit festen Regeln. Keins braucht ein trainiertes Modell.

**Schritt 1: Armwinkel (van Hees 2015)**

```
Winkel = atan( a_z ÷ Wurzel(a_x² + a_y²) ) × 180 ÷ π
```

- `a_z` ist die Achse senkrecht zur Haut.
- Der Winkel wird über je 5 Sekunden gemittelt.
- Die Veröffentlichung von 2018 druckt dieselbe Formel ohne Wurzel. Maßgeblich ist die Fassung von 2015.

**Schritt 2: Schlaffenster (van Hees 2018)**

1. Betrag der Änderung des Winkels zwischen aufeinanderfolgenden 5-Sekunden-Werten bilden.
2. Darüber einen gleitenden Median mit 5 Minuten Fensterbreite legen.
3. Schwelle je Tag (12 Uhr bis 12 Uhr): das 10. Perzentil dieser Werte, multipliziert mit 15.
4. Blöcke unter der Schwelle suchen und nur die behalten, die länger als 30 Minuten dauern.
5. Lücken von weniger als 60 Minuten zwischen solchen Blöcken dazuzählen.
6. Der längste Block des Tages ist das Schlaffenster.

Den Faktor 15 haben die Autoren durch Sichtprüfung gefunden, nicht durch Optimierung.

**Schritt 3: Schlaf und Wach im Fenster (van Hees 2015)**

Als Schlaf gilt jeder Abschnitt, in dem sich der Winkel mindestens 5 Minuten lang um nicht mehr als 5° ändert. Alles andere im Schlaffenster ist Wachzeit.

**Gegenprobe über den Puls (Perez-Pozuelo 2022)**

Ein zweites Verfahren bestimmt das Schlaffenster nur aus dem Puls:

- Schlaf, wenn der Puls unter dem 0,325-Quantil der eigenen 24-Stunden-Verteilung liegt (Tag ab 15 Uhr gerechnet).
- Glättung mit einem gleitenden Median über 5 Minuten, Blöcke ab 20 Minuten, Lücken bis 90 Minuten werden überbrückt.
- Die Ränder werden über die Streuung des Pulses nachgeschärft (gleitende Standardabweichung über 10 Minuten, Schwelle 6 Schläge/min).

Die App rechnet beide Fenster. Weichen sie stark voneinander ab, wird die Nacht als unsicher markiert und zur Korrektur angeboten. Die Grenze dafür ist eine eigene Festlegung.

**Validierung gegen das Schlaflabor**

| Verfahren | Stichprobe | Ergebnis |
|---|---|---|
| van Hees 2015, Schlaf im Fenster | 28 Patienten einer Schlafklinik | Übereinstimmung 83 %, Schlaf zu 91 % erkannt, Wach zu 45 %, Schlafdauer im Mittel 31 min zu lang (Streuung 38 min) |
| van Hees 2018, Schlaffenster | 22 Gesunde | Einschlafzeit im Mittel 20 min zu früh, mittlerer Fehler 33 min. Aufwachzeit mittlerer Fehler 21 min. Dauer des Fensters im Mittel 2 min daneben, mittlerer Fehler 38 min |
| van Hees 2018, Schlaffenster | 28 Patienten | Einschlafzeit mittlerer Fehler 31 bis 40 min, Aufwachzeit 33 bis 47 min, Dauer 64 bis 71 min. Bei 7 von 28 lag das Fenster um mehr als 2 Stunden daneben. Effizienz etwa 9 Prozentpunkte zu hoch |
| Patterson 2023, unabhängige Nachprüfung der Regel von 2015 | dieselben 28 Patienten | Übereinstimmung 76 %, Schlaf 84 %, Wach 48 %. Einfache Regeln schätzen die Schlafkennzahlen so robust wie trainierte Modelle |
| Perez-Pozuelo 2022, Puls-Verfahren | 22 Personen, Apple Watch | Schlafdauer im Mittel 29 min zu kurz. Das Winkel-Verfahren lag im selben Datensatz 44 min zu lang |

**Offene Punkte:**

- Alle Validierungen nutzten Beschleunigungsdaten mit 50 bis 100 Messungen pro Sekunde. Das Armband liefert die Lage etwa einmal pro Sekunde. Das Verfahren selbst braucht nur 5-Sekunden-Mittel, es sollte also reichen. Eine Studie dazu wurde nicht gefunden. **Vor allem anderen an eigenen Nächten prüfen.**
- Das Verfahren findet nur das längste Schlaffenster des Tages. Nickerchen werden zunächst nicht ausgewertet.
- Hautkontakt 0 heißt nicht getragen und schließt Schlaf aus. Eigene Festlegung.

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

- Die Schlafdauer ist im Mittel auf etwa 10 bis 30 Minuten genau, einzelne Nächte können um mehr als eine Stunde abweichen.
- Ruhiges Wachliegen sieht wie Schlaf aus. Nur etwa die Hälfte der Wachzeit wird erkannt. Wachzeit und Aufwachphasen sind Untergrenzen.
- Die Effizienz fällt etwa 4 bis 5 Prozentpunkte zu hoch aus.

### 4.4 Richtwerte (belegt)

| Kennzahl | gut | nicht gut | Quelle |
|---|---|---|---|
| Schlafdauer, 18 bis 64 Jahre | 7 bis 9 Stunden | unter 6 oder über 10 Stunden (18 bis 25 Jahre: über 11) | National Sleep Foundation 2015 |
| Schlafdauer, ab 65 Jahre | 7 bis 8 Stunden | unter 5 oder über 9 Stunden | National Sleep Foundation 2015 |
| Schlafdauer | regelmäßig mindestens 7 Stunden | | AASM und Sleep Research Society 2015 |
| Schlafeffizienz | ab 85 % | bis 74 % | National Sleep Foundation 2017 |
| Wachzeit nach dem Einschlafen | höchstens 20 Minuten | ab 41 Minuten | National Sleep Foundation 2017 |
| Aufwachphasen über 5 Minuten | höchstens eine pro Nacht | vier oder mehr | National Sleep Foundation 2017 |
| Einschlafdauer | höchstens 30 Minuten | ab 46 Minuten | National Sleep Foundation 2017, in der App nicht messbar |

Zwischen „gut“ und „nicht gut“ liegt ein Bereich, für den sich das Gremium nicht festgelegt hat. Die App zeigt ihn neutral.

**Was hinter der Schlafdauer steht:**

- In Metaanalysen großer Kohorten ist das Sterberisiko bei etwa 7 Stunden am niedrigsten. Jede Stunde weniger erhöht es um etwa 6 %, jede Stunde mehr um etwa 13 % (Yin 2017). Die Studien beruhen auf selbst berichteter Schlafdauer und zeigen einen Zusammenhang, keine Ursache.
- 14 Tage mit höchstens 6 Stunden im Bett führen zu Leistungseinbußen wie nach bis zu zwei durchwachten Nächten. Die eigene Müdigkeit spiegelt das nicht wider (Van Dongen 2003, 48 Personen).

### 4.5 Schlafziel statt errechnetem Schlafbedarf (eigene Festlegung)

WHOOP errechnet einen täglichen Schlafbedarf aus einer persönlichen Basis, der Belastung und der Schlafschuld. Die Formel ist nicht veröffentlicht. Ein geprüftes Verfahren, den individuellen Bedarf oder eine Schlafschuld aus Armbanddaten zu bestimmen, wurde nicht gefunden. Das einzige gefundene Verfahren braucht mehrere Tage verlängerten Schlaf im Labor (Kitamura 2016).

Die App rechnet deshalb gegen ein Ziel, das der Nutzer selbst einstellt, und zeigt daneben den Richtwert von 7 bis 9 Stunden.

### 4.6 Regelmäßigkeit (belegt)

**Sleep Regularity Index (Phillips 2017)**

Der Index gibt an, wie wahrscheinlich man zu zwei Zeitpunkten im Abstand von 24 Stunden im selben Zustand ist (schlafend oder wach):

```
SRI = −100 + 200 ÷ (M × (N − 1)) × Anzahl der übereinstimmenden Paare
```

- `M` ist die Zahl der Zeitabschnitte pro Tag, `N` die Zahl der Tage.
- Ein Paar sind zwei Abschnitte im Abstand von genau 24 Stunden. Es stimmt überein, wenn beide Schlaf oder beide Wach sind.
- 100 heißt jeden Tag gleich, 0 heißt zufällig.
- Formel nach Lunsford-Avery 2018, dort mit Abschnitten von 30 Sekunden. Die App rechnet mit Minuten wie Phillips 2017.
- Voraussetzung: mindestens 5 Tage mit gültigen Paaren (Windred 2024: mindestens 120 Stunden).

**Was dafür spricht:** In der UK Biobank (60.977 Personen mit Bewegungssensor, 7 Tage) sagt die Regelmäßigkeit die Sterblichkeit besser vorher als die Schlafdauer. Gegenüber dem unregelmäßigsten Fünftel haben die anderen ein um 20 bis 30 % niedrigeres Sterberisiko, wenn Alter, Lebensstil und Vorerkrankungen herausgerechnet sind (Windred 2024). Ohne diese Bereinigung sind es 28 bis 48 %. Das ist ein Zusammenhang, kein Beweis für Ursache.

**Vergleichswerte sind nicht übertragbar.** In derselben Kohorte liegt der mittlere SRI je nach Auswertung bei 81 (Windred 2024) oder bei 60 (Cribb 2023). Die App bewertet den SRI deshalb nicht gegen fremde Schwellen, sondern zeigt ihn im eigenen Verlauf.

**Zweite Kennzahl mit festen Stufen: Streuung der Einschlafzeit (Huang 2020)**

Standardabweichung der Einschlafzeit über 7 Tage, in einer Kohorte mit 1.992 Personen gegen Herz-Kreislauf-Ereignisse geprüft:

| Streuung der Einschlafzeit | Risiko gegenüber der ruhigsten Gruppe |
|---|---|
| bis 30 Minuten | Vergleichsgruppe |
| 31 bis 60 Minuten | 1,16-fach |
| 61 bis 90 Minuten | 1,52-fach |
| über 90 Minuten | 2,11-fach |

Für die Streuung der Schlafdauer gilt Entsprechendes: bis 60 Minuten Vergleichsgruppe, über 120 Minuten 2,14-faches Risiko. Solche Streuungsmaße brauchen mehr als eine Woche Daten, um stabil zu sein (Fischer 2021).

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

- Alle Verfahren sind an Schlaflabor-Daten trainierte Modelle. Ein geprüftes Verfahren mit festen Regeln wurde nicht gefunden.
- Die Fehler von WHOOP 3.0 und 4.0 gehen in entgegengesetzte Richtungen (Tiefschlaf einmal 20 min zu wenig, einmal 31 min zu viel). Die Phasen sind also nicht nur ungenau, sondern je nach Verfahren anders verzerrt.
- Für Zielwerte fehlt die Grundlage: Das Gremium der National Sleep Foundation fand 2017 bei der Schlafarchitektur wenig Einigkeit. Genannt werden für Erwachsene 21 bis 30 % REM und 16 bis 20 % Tiefschlaf als gut.
- Mit dem Alter sinkt der Tiefschlaf-Anteil um etwa 2 Prozentpunkte pro Jahrzehnt (Ohayon 2004). Eine neuere Metaanalyse findet dafür keinen gesicherten Effekt (Boulos 2019).

**Umgang in der App:**

- Phasen sind nachrangig und kommen erst, wenn Dauer, Wachzeit und Regelmäßigkeit an echten Nächten stimmen.
- Sie werden als grobe Schätzung gekennzeichnet, mit einem Fehler in der Größenordnung von 30 Minuten pro Phase.
- Verglichen wird nur mit dem eigenen Schnitt der letzten Wochen, ohne „gut“ oder „schlecht“.
- Umsetzung in zwei Schritten: zuerst Wach, NREM und REM mit einem kleinen Modell, das auf den Daten von Walch trainiert ist. Die Trennung von Leicht und Tief folgt nur, wenn sie an echten Nächten plausibel ausfällt. Ob ein auf Apple-Watch-Daten trainiertes Modell auf WHOOP-Daten funktioniert, ist ungeprüft.

## 5. Belastung

Alle Berechnungen in diesem Abschnitt nutzen den Median des Pulses je Minute, nicht den Sekundenwert. Der Sekundenwert des WHOOP 4.0 ist bei Bewegung zu ungenau (Abschnitt 2).

### 5.1 Herzfrequenzreserve und Zonen (eingeschränkt)

```
Anteil = (Puls − Ruhepuls) ÷ (Maximalpuls − Ruhepuls)
```

Der Anteil an der Herzfrequenzreserve entspricht dem Anteil an der Sauerstoffreserve, gemessen an 63 Personen mit Steigung 1,00 (Swain & Leutholtz 1997).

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
- Der Fehler im Einzelfall liegt bei etwa 10 Schlägen/min. Eine Nachprüfung an 4.045 Laufbandtests ergibt 9,2 Schläge/min für Tanaka, 9,7 für die Formel von Nes (211 − 0,64 × Alter) und 9,8 für 220 − Alter (Kasiak 2023). Keine Formel ist im Einzelfall deutlich besser.
- **Eigene Höchstwerte ersetzen die Formel.** Im Feld gemessene Höchstwerte unterscheiden sich im Mittel nicht von Laborwerten (Boudet 2002, 16 Personen), schwanken bei derselben Person aber um etwa 6 Schläge/min. Der Median mehrerer Höchstwerte ist stabiler als ein einzelner.
- **Regel in der App (eigene Festlegung):** Es gilt der höhere Wert aus Formel und eigenem Höchstwert. Ein eigener Höchstwert zählt nur als Minutenmedian und erst, wenn er mehrfach erreicht wurde. Einzelne Sekundenspitzen zählen nie, weil die Messung am Handgelenk Ausreißer erzeugt.

**Ruhepuls:**

- Die Methode nach Karvonen legt nicht fest, welcher Ruhepuls gemeint ist. Liegend und sitzend gemessene Werte führen zu spürbar verschiedenen Zonen (Peters 2021).
- Der Puls im Schlaf liegt unter dem Ruhepuls im Wachen. Jeder Schlag weniger senkt die Grenze zur moderaten Zone um 0,6 Schläge. Liegt der Schlafwert 8 Schläge/min tiefer, beginnt die moderate Zone etwa 5 Schläge/min zu früh.
- **Eigene Festlegung:** Für die Zonen gilt der Ruhepuls im Wachen, berechnet als Median der bewegungslosen Wachfenster der letzten 28 Tage (Abschnitt 7.3). Bis genug Tage vorliegen, gilt der Ruhepuls der Nacht, mit Hinweis.

### 5.2 Bewegung pro Woche (belegt)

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

**Grenze dieser Zählweise:** Die Bevölkerungsstudien messen die Intensität absolut, also unabhängig von der Fitness. Die App misst sie relativ zur eigenen Herzfrequenzreserve. Das Zählen ab 40 % ist gegen Atemgasmessung geprüft und trifft die Schwelle gut (Warner 2025, 74 Personen). Bei fitten Menschen zählt es aber weniger Minuten als die absolute Definition, bei untrainierten mehr. Die App nennt den Wert deshalb „Minuten nach eigener Intensität“.

### 5.3 Tagesbelastung als TRIMP (eingeschränkt)

Banisters Trainingsimpuls:

```
TRIMP = Σ über alle gezählten Minuten:  Anteil × A × e^(B × Anteil)

Männer:  A = 0,64   B = 1,92
Frauen:  A = 0,86   B = 1,67
```

Das Gewicht steigt exponentiell mit der Intensität. Die Konstanten bilden den Anstieg des Blutlaktats bei stufenweise gesteigerter Belastung nach.

**Was dafür spricht:**

- TRIMP hängt mit Ausdauer-Anpassungen deutlich besser zusammen als das subjektive Belastungsempfinden: r = 0,63 gegenüber 0,06 für die Veränderung der maximalen Sauerstoffaufnahme (Clemente 2025, Metaanalyse, 40 Studien, 726 Teamsportler). Die Autoren stufen die Sicherheit der Aussage als sehr niedrig ein.
- Von den pulsbasierten Verfahren sind ohne Labor nur zwei berechenbar: Banister und die Zonenpunkte nach Edwards. Banister hat keine Sprünge an Zonengrenzen.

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
- Alle Studien zur Aussagekraft stammen aus dem Leistungssport.

**Abweichungen vom Original (eigene Festlegungen):**

- Das Original rechnet mit dem mittleren Puls einer Trainingseinheit. Die App summiert pro Minute. Das ist veröffentlichte Praxis und ergibt etwa 9 % höhere Werte, weil der Mittelwert wechselnde Intensität unterschätzt (García-Ramos 2015).
- Die App rechnet über den ganzen Tag statt je Einheit. Gezählt werden nur Minuten ab 40 % der Herzfrequenzreserve und mit Bewegung. Sonst ergäbe der Ruhepuls über 24 Stunden mehr TRIMP als eine Trainingseinheit. Eine begutachtete Schwelle dafür gibt es nicht. Die einzige gefundene Beschreibung einer Ganztags-Variante setzt sie bei 30 % an (Phillips 2025, nicht begutachtet).
- Der Wert ist damit ein eigener Index und nicht mit TRIMP-Werten aus der Literatur vergleichbar.
- Für den Tageswert gibt es keinen wissenschaftlichen Zielwert. Angezeigt wird er im Vergleich mit dem eigenen Schnitt der letzten Wochen.

### 5.4 Was die App bewusst nicht zeigt

| Kennzahl | Grund |
|---|---|
| Verhältnis von akuter zu chronischer Last mit „optimalem Bereich“ 0,8 bis 1,3 (Gabbett 2016) | aus Cricket, Rugby und Australian Football abgeleitet. Spätere Prüfungen finden keine Belege für den Nutzen und raten davon ab (Impellizzeri 2020, Wang 2020) |
| Monotonie und „Strain“ nach Foster 1998 | an 25 Personen entwickelt, nur individuelle Schwellen |
| Fitness- und Form-Kurven nach Banister | die Parameter lassen sich nicht stabil schätzen (Hellard 2006) |
| Nachbau von WHOOP Strain | siehe 5.5 |

Stattdessen zeigt die App die Summe der Belastung über 7 und über 28 Tage als einfachen Verlauf, ohne Verhältniszahl und ohne Bewertung.

### 5.5 WHOOP Strain

WHOOP berechnet eine Zahl von 0 bis 21 aus der Zeit in den Pulszonen, inzwischen ergänzt um eine geschätzte Muskellast, und nennt die Formel nur „nichtlinear“. Eine veröffentlichte Formel oder unabhängige Prüfung wurde nicht gefunden. In einer kleinen Studie hängt der Wert nur schwach mit dem Belastungsempfinden zusammen (Frey 2026, 11 Personen, r = 0,29). Die App bildet die Skala nicht nach.

## 6. Erholung

### 6.1 Messgrößen der Nacht (belegt)

- **HRV:** RMSSD je gültigem 5-Minuten-Fenster, gemittelt über das ganze Schlaffenster, danach logarithmiert.
- **Ruhepuls:** mittlerer Puls über dieselben Fenster.

**Warum die ganze Nacht:**

- Die Prüfungen des WHOOP gegen EKG und Brustgurt beziehen sich auf den Mittelwert der ganzen Nacht (Miller 2022, Dial 2025).
- Der Mittelwert der ganzen Nacht streut von Nacht zu Nacht am wenigsten: 10 bis 12 % gegenüber 13 bis 16 % am Morgen und 21 % am Abend (Mishica 2022).
- Die Wiederholbarkeit ist hoch: Übereinstimmung zwischen Nächten 0,97 bis 0,98 für den Puls und 0,92 bis 0,97 für lnRMSSD (Nuuttila 2022).
- Gleichwertig ist ein Abschnitt von 4 Stunden, der 30 Minuten nach dem Einschlafen beginnt (Nuuttila 2022). Er ist die Ausweichlösung, falls kurze oder zerstückelte Nächte den Mittelwert verzerren.

**Warum nicht nur der Tiefschlaf:** WHOOP gewichtet nach eigenen Angaben die Tiefschlaf-Phasen stärker. Am Handgelenk wird der Tiefschlaf aber im Mittel 35 Minuten falsch verortet. Die Abweichung der HRV vom EKG in einzelnen Nächten wächst dadurch von unter 7 % auf bis zu 22 % (Bellenger 2021). Die App verwendet die Schlafphasen für die HRV nicht.

**Änderung gegenüber der ersten Fassung:** Der Ruhepuls war als niedrigster 5-Minuten-Wert der Nacht geplant. Die geprüften Verfahren nutzen den Mittelwert der Nacht.

### 6.2 Normalbereich der HRV (eingeschränkt)

Verfahren nach Plews und Buchheit, wie es in den Studien zu HRV-gesteuertem Training verwendet wird:

```
Wert          = Mittelwert von lnRMSSD über die letzten 7 Nächte
Normalbereich = Mittelwert der letzten 28 Nächte ± 0,5 × Standardabweichung
```

- Der 7-Tage-Mittelwert hängt deutlich besser mit der Leistungsfähigkeit zusammen als eine einzelne Messung. Er braucht mindestens 3 gültige Nächte pro Woche (Plews 2014).
- Die Grenze von ± 0,5 Standardabweichungen geht auf Plews 2012 zurück. Vesterinen 2016 und Javaloyes 2019 haben sie in Trainingsstudien verwendet, Nuuttila 2022 mit Nachtwerten vom Handgelenk, also mit Daten wie denen der App.
- Die Standardabweichung wird über die einzelnen Nächte gerechnet. Ob die Originalarbeit das genauso meint, ist am Volltext zu prüfen (Abschnitt 9).
- Einordnung der Größe: Die kleinste bedeutsame Veränderung von lnRMSSD liegt bei etwa 3 %, der Messfehler einer einzelnen Messung bei etwa 12 % (Buchheit 2014).

**Nur als Verlauf, ohne Schwelle:** die Streuung von lnRMSSD innerhalb der Woche und das Verhältnis von lnRMSSD zum Schlagabstand. Buchheit 2014 empfiehlt beide zur Deutung, nennt aber keine Zahlen.

### 6.3 Auffälliger Ruhepuls (belegt)

Regel aus dem Verfahren „NightSignal“ (Alavi 2022, 3.318 Personen):

- **Baseline:** Median der Nachtmittelwerte aller bisherigen Nächte.
- **Hinweis:** Nachtmittel mindestens 3 Schläge/min über der Baseline.
- **Auffällig:** an zwei Nächten in Folge mindestens 4 Schläge/min über der Baseline.
- Ab 7 Nächten nutzbar.

Geprüft wurde die Regel an Covid-Infektionen: 80 % der Fälle erkannt, 88 % der unauffälligen Zeiten richtig belassen. Häufige Fehlalarme kamen von Alkohol, Belastung und hartem Training.

Zur Einordnung: Bei einem Fünftel der Menschen schwankt der Ruhepuls in mindestens einer Woche um 10 Schläge/min oder mehr (Quer 2020).

### 6.4 Darstellung in drei Stufen (eigene Festlegung)

Die beiden Bausteine sind veröffentlicht, ihre Verknüpfung zu drei Stufen ist eine eigene Festlegung:

| Stufe | Bedingung |
|---|---|
| Normal | HRV im Normalbereich und Ruhepuls nicht auffällig |
| Unter Normal | HRV unter dem Normalbereich oder Ruhepuls auffällig |
| Über Normal | HRV über dem Normalbereich und Ruhepuls nicht erhöht |

- Das brauchbarste Warnsignal ist ein über mehrere Nächte erhöhter Ruhepuls bei gesunkener HRV, zum Beispiel bei einem Infekt oder zu viel Training.
- Eine ungewöhnlich hohe HRV ist nicht automatisch gut. Bei sehr niedrigem Puls sagt die HRV weniger aus (Buchheit 2014). Die Stufe wird nur als Abweichung gezeigt.
- Zur Stufe zeigt die App immer die beiden Werte, aus denen sie entsteht.

### 6.5 Was die Nachtwerte außer Erholung verändert (belegt)

| Einfluss | Wirkung | Quelle |
|---|---|---|
| Alkohol | in den ersten 3 Stunden Schlaf Puls +1,4 / +4,0 / +8,7 Schläge/min und RMSSD −2,0 / −5,7 / −12,9 ms bei wenig / mittel / viel Alkohol | Pietilä 2018, 4.098 Personen |
| Spätes hartes Training | endet es 2 Stunden vor dem Einschlafen: Ruhepuls +3,9 Schläge/min, HRV −14 %. Endet es mindestens 4 Stunden vorher: kein Effekt | Leota 2025, 14.689 WHOOP-Nutzer |
| Spätes Zubettgehen | 30 Minuten später als üblich: Ruhepuls +0,2 Schläge/min | Faust 2020 |
| Zyklus | RMSSD in der zweiten Zyklushälfte etwa 3 % niedriger | de Jager 2026, Übersicht über 10 Studien |
| Infekt | Ruhepuls steigt, oft vor den ersten Symptomen | Alavi 2022, Mishra 2020 |

Die App zeigt diese Liste als mögliche Ursachen, wenn die Stufe „Unter Normal“ erscheint.

### 6.6 Warum kein Prozentwert

- WHOOP berechnet Recovery aus HRV, Ruhepuls und Schlafleistung. Die Gewichte sind nicht veröffentlicht, eine unabhängige Prüfung wurde nicht gefunden.
- Eine Übersicht über 14 zusammengesetzte Scores von 10 Herstellern stellt fest, dass kein Hersteller seine Formel offenlegt und kaum einer Belege vorlegt (Doherty 2025). Einen veröffentlichten, geprüften Erholungs-Score gibt es nicht.
- Training nach der HRV zu steuern verbessert die Leistung im Mittel nicht nachweisbar: Zwei Metaanalysen finden Effekte von 0,08 und 0,20, beide nicht signifikant (Düking 2021, Manresa-Rocamora 2021). Nachweisbar sind kleine Vorteile bei Werten unterhalb der Höchstleistung (0,30) und bei der HRV selbst (0,50).

## 7. Aktivierung in Ruhe (statt „Stress“)

### 7.1 Was sich messen lässt (schwach)

**Im Labor** verändert mentale Belastung Puls und HRV messbar. Eine Metaanalyse von 12 Studien mit EKG findet unter Belastung im Mittel 142 ms kürzere Abstände zwischen den Herzschlägen und eine um 12 ms niedrigere RMSSD, bei großer Streuung zwischen den Studien (Castaldo 2015). Die oft zitierte Arbeit von Kim 2018 ist trotz ihres Titels keine rechnerische Metaanalyse, sondern eine Übersicht über 37 Arbeiten. Sie nennt die Veränderungen der HRV selbst uneinheitlich.

**Im Alltag** trägt das kaum:

| Studie | Ergebnis |
|---|---|
| Martinez 2022, 657 Personen, 14.695 Befragungen über 8 Wochen, Garmin-Armband | Die HRV-Maße erklären im Schnitt 1 % der Schwankung des berichteten Stresses, im besten Zeitfenster (8 bis 18 Uhr) 2,2 %. RMSSD gehört nicht zu den Maßen mit Zusammenhang |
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

**Folge:** Die Aktivierung wird aus dem Puls berechnet. RMSSD wird in denselben Fenstern mitgeführt, wenn mindestens 2 Minuten lückenlose Intervalle vorliegen, und nur ergänzend gezeigt. 2 Minuten reichen für RMSSD aus (Munoz 2015, 3.387 Personen: Übereinstimmung mit 5 Minuten r = 0,99).

### 7.3 Berechnung

Angelehnt an Presby 2023, das einzige gefundene veröffentlichte Verfahren für Tageswerte am Handgelenk:

1. **Fenster:** 5 Minuten, alle 30 Sekunden weitergeschoben, nur ohne Bewegung und mit durchgehendem Hautkontakt (Abschnitt 3.3).
2. **Wert je Fenster:** mittlerer Puls.
3. **Baseline:** eigener Median für dieselbe Stunde des Tages über 28 Tage. Puls und HRV folgen einem Tagesrhythmus: Nach dem Aufwachen steigt der Puls etwa 2,5 Stunden lang und bleibt dann rund 10 Stunden nahezu gleich.
4. **Abweichung:** Puls des Fensters minus Baseline, in Schlägen pro Minute, zusammengefasst in Abschnitte von 30 Minuten.
5. **Nach dem Training ausblenden:** Nach einem mittleren oder harten Lauf bleibt der Ruhepuls mindestens 3 bis 3,5 Stunden erhöht und die HRV mindestens 4,5 bis 5 Stunden gesenkt. Die Studie hat nur 5 Stunden beobachtet, es sind also Mindestwerte. Die App blendet 3,5 Stunden aus. Nach harten Einheiten erholt sich die HRV erst nach 24 bis 48 Stunden vollständig (Stanley 2013), der Rest des Tages wird deshalb markiert.

**Voraussetzungen:**

- Die Studie verlangt mindestens 25 Tage Daten in 28 Tagen. Die App zeigt die Einordnung ab 14 Tagen als vorläufig und ab 25 Tagen ohne Vorbehalt. Die 14 Tage sind eine eigene Festlegung.

**Eigene Festlegungen:**

- Die Grenzen für „erhöht“ und „stark erhöht“. Eine geprüfte Schwelle in Schlägen pro Minute gibt es für Tageswerte nicht. Vorgesehen ist die Lage in der eigenen Verteilung für diese Stunde. Die Grenzen werden an echten Daten bestimmt.
- Eine Abweichung zählt erst, wenn sie mindestens 7,5 Minuten anhält. Die Dauer ist an Verkuil 2016 angelehnt.

**Bewusst nicht umgesetzt:** Verfahren, die den durch Bewegung erklärbaren Puls herausrechnen („zusätzliche Herzfrequenz“ nach Myrtek, Verkuil 2016, Brown 2020). Sie brauchen die Bewegungsstärke mit mindestens 30 Messungen pro Sekunde und teils eine Eichung je Person, und sie sind nur an kleinen Gruppen geprüft.

### 7.4 Was den Wert außer Stress hebt

| Einfluss | Größenordnung | Quelle |
|---|---|---|
| Training | Puls mindestens 3,5 h erhöht, HRV 24 bis 48 h gesenkt | Presby 2023, Stanley 2013 |
| Alkohol | in den ersten 3 Stunden Schlaf Puls +1,4 / +4,0 / +8,7 Schläge/min und RMSSD −2,0 / −5,7 / −12,9 ms bei wenig / mittel / viel Alkohol | Pietilä 2018, 4.098 Personen |
| Mahlzeiten | Herzleistung 30 bis 60 min nach dem Essen am höchsten, nach kleinen Mahlzeiten nach 2 h wieder normal | Waaler 1991, nur 4 Personen |
| Mittagspause | Puls ohne Bewegung zwischen 12 und 13 Uhr erhöht | Myrtek 1999 |
| Hitze, Infekt, Reisen | heben den Puls ebenfalls | Alavi 2022 |
| Haltung | Die Körperhaltung verändert den Puls messbar. Bewegungslos heißt nicht ruhend, auch Stehen und Sprechen zählen dazu | van de Ven 2024 |

Die App kann diese Ursachen nicht unterscheiden. Sie zeigt die Liste als Hinweis am Wert.

### 7.5 Was die App nicht behauptet

- Sie erkennt keinen psychischen Stress und keine Gefühle.
- Der Wert muss nicht zum eigenen Empfinden passen.
- Er ist nicht mit den Stress-Werten von WHOOP oder Garmin vergleichbar. Für WHOOPs Skala von 0 bis 3 gibt es keine veröffentlichte Formel und keine unabhängige Prüfung.
- Er sagt nichts über Cortisol, Burnout oder Krankheit.

### 7.6 Besser belegt: der Trend über mehrere Nächte

Ruhepuls und HRV im Schlaf sind der tragfähigere Hinweis auf anhaltende Belastung. Im Schlaf stimmt die Messung am Handgelenk, Haltung, Bewegung und Mahlzeiten spielen keine Rolle, und es gibt einen Versuch mit Zufallszuteilung: Eine Belastung vor dem Einschlafen senkt die HRV im Schlaf (Hall 2004, 59 Personen). Belastung und Grübeln am Tag wirken bis in die Nacht nach (Brosschot 2007). Auch dieser Trend ist nicht eindeutig, weil Alkohol, Infekte und Training dasselbe bewirken. Er wird in Abschnitt 6 berechnet.

## 8. Weitere Werte

### 8.1 Atemfrequenz im Schlaf (belegt)

Der Herzschlag wird beim Einatmen schneller und beim Ausatmen langsamer. Aus dieser Schwankung lässt sich die Atemfrequenz ablesen.

**Verfahren (Natarajan 2021, für Fitbit veröffentlicht):**

1. Die RR-Intervalle in ruhigen 5-Minuten-Fenstern im Schlaf auf 512 gleichmäßige Stützstellen umrechnen und den Mittelwert abziehen.
2. Das Frequenzspektrum bilden (Hann-Fenster, Fourier-Transformation).
3. Den höchsten Ausschlag zwischen 0,137 und 0,5 Hz suchen, das entspricht 8 bis 30 Atemzügen pro Minute. Fenster ohne klaren Ausschlag verwerfen.
4. Nachtwert: Median über alle gültigen Fenster.

**Genauigkeit:**

- Fitbit gegen Atemsensor an der Nase: mittlerer Fehler 0,46 Atemzüge/min (28 Personen).
- WHOOP gegen Schlaflabor: Abweichung im Mittel 1,8 %, Streuung 6,7 % (Berryhill 2020, 32 Personen, von WHOOP mitverfasst).
- Auf einzelnen kurzen Fenstern im Wachen ist das Verfahren ungenau (±5 Atemzüge/min, Charlton 2016). Erst die Mittelung über die Nacht macht es brauchbar.

**Einordnung:**

- 90 % der Nachtwerte liegen zwischen 11,8 und 19,2 Atemzügen/min, der Mittelwert bei 15,4 (Natarajan 2021).
- Bei derselben Person schwankt der Wert nur um etwa 0,5 Atemzüge/min. Ein Anstieg ist deshalb ein empfindliches Zeichen, zum Beispiel für einen Infekt.
- Baseline: Median der Nächte von vor 21 bis vor 7 Tagen (Miller 2020). Die jüngsten Nächte bleiben außen vor, damit ein beginnender Infekt die Baseline nicht verschiebt.

### 8.2 Kalorien (schwach)

Kein Armband misst den Energieverbrauch genau. In einer Prüfung von sieben Geräten blieb keins unter 20 % Fehler, die mittleren Fehler lagen zwischen 27 und 93 % (Shcherbina 2017, 60 Personen). Die App zeigt deshalb nur einen gerundeten Wert mit dem Hinweis „etwa ±20 bis 30 %“.

**Grundumsatz (Mifflin 1990, 498 Personen):**

```
Männer:  10 × Gewicht(kg) + 6,25 × Größe(cm) − 5 × Alter + 5     kcal pro Tag
Frauen:  10 × Gewicht(kg) + 6,25 × Größe(cm) − 5 × Alter − 161   kcal pro Tag
```

**Verbrauch bei Belastung (Keytel 2005, 115 Personen von 18 bis 45 Jahren):**

```
Männer:  −55,0969 + 0,6309 × Puls + 0,1988 × Gewicht(kg) + 0,2017 × Alter   kJ pro Minute
Frauen:  −20,4022 + 0,4472 × Puls − 0,1263 × Gewicht(kg) + 0,074 × Alter    kJ pro Minute
```

- Geteilt durch 4,184 ergibt das kcal.
- Die Formel erklärt 73 % der Streuung und wurde nur bei gleichmäßiger Belastung von 57 bis 90 % des Maximalpulses bestimmt. **In Ruhe ist sie falsch:** Bei Puls 50 ergibt sie für einen 80 kg schweren 40-Jährigen etwa null.
- Die App verwendet sie deshalb nur für Minuten ab der moderaten Zone und den Grundumsatz für alle übrigen. Der Wert nach Keytel enthält den Grundumsatz bereits, er wird nicht addiert.

### 8.3 Puls-Erholung nach Belastung (schwach, nur als eigener Verlauf)

Als Risikomarker gilt ein Abfall von höchstens 12 Schlägen in der ersten Minute nach einem Belastungstest (Cole 1999, 2.428 Patienten). Der Grenzwert hängt vom Testablauf ab und lässt sich nicht auf den Alltag übertragen. Außerhalb eines genormten Tests ist der Wert nur mäßig wiederholbar. Die App zeigt ihn frühestens später und nur als eigenen Verlauf nach vergleichbaren Einheiten, ohne Bewertung.

### 8.4 SpO2 und Hauttemperatur

Rohwerte ohne bekannte Umrechnung. Sie werden nur gespeichert.

### 8.5 Profilangaben (eigene Festlegungen)

Die Einstellungen fragen Geschlecht, Geburtsjahr, Größe und Gewicht ab. Erholung, HRV und Schlaf nutzen diese Angaben nicht, dort zählt nur der Vergleich mit den eigenen Werten (Abschnitt 3.4).

| Angabe | Geht ein in | Formel |
|---|---|---|
| Alter | Maximalpuls, damit Zonen, Bewegungsminuten und Belastung | Tanaka: 208 − 0,7 × Alter (5.1) |
| Geschlecht | Gewichtung der Belastung, Grundumsatz | Banister (5.3), Mifflin (8.2) |
| Größe, Gewicht | Grundumsatz, später Verbrauch bei Belastung | Mifflin, Keytel (8.2) |

- **Geburtsjahr statt Alter:** Das Alter ist Kalenderjahr minus Geburtsjahr und vor dem Geburtstag ein Jahr zu hoch. Das verschiebt den Maximalpuls um 0,7 Schläge/min und den Grundumsatz um 5 kcal, beides weit unter dem Fehler der Formeln.
- **Keine Angabe beim Geschlecht:** Es gilt das Mittel der Ergebnisse für Frauen und Männer. Beim Grundumsatz ist das ein Summand von −78 kcal, bei der Belastung das Mittel der beiden Gewichte nach Banister.
- **Fehlende Angaben:** Ein Wert, der eine fehlende Angabe braucht, wird nicht berechnet. Die App setzt keine Ersatzwerte ein.
- **Eigener Maximalpuls:** Ein von Hand eingetragener Wert ersetzt die Formel ganz, etwa aus einem Belastungstest. Er geht auch der Regel aus Abschnitt 5.1 vor, nach der sonst der höhere Wert aus Formel und gemessenem Höchstwert gilt. Beim Einschalten beginnt das Feld mit dem Wert aus dem Alter, ohne Geburtsjahr mit 180, dem Wert für 40 Jahre.
- **Ruhepuls in den Einstellungen:** Für die angezeigte Grenze der moderaten Bewegung nimmt die App 60 Schläge/min an, bis sie den Ruhepuls selbst misst. Danach gilt die Regel aus Abschnitt 5.1.
- **Grenzen der Eingabe:** Alter 10 bis 100 Jahre, Größe 100 bis 230 cm, Gewicht 30 bis 250 kg, Schlafziel 5 bis 12 Stunden in halben Stunden, Bewegung pro Woche 30 bis 600 Minuten in Zehnerschritten, eigener Maximalpuls 120 bis 230 Schläge/min. Voreingestellt sind 8 Stunden Schlaf (Abschnitt 4.5) und 150 Minuten Bewegung (Abschnitt 5.2).
- **Speicherort:** `profil.json` im Ordner „Daten“ neben der Datenbank, nur auf dem iPhone und von Backups ausgenommen. Ein unbekannter Wert beim Geschlecht, etwa aus einer neueren Version, wird als „keine Angabe“ gelesen.

Umgesetzt in `ios/Packages/BandKit/Sources/BandKit/Profile.swift` (`Profile`, `ProfileEstimates`), getestet in `ProfileTests.swift`.

## 9. Prüfstatus der Quellen

Die Recherche vom 07.12.2026 hat jede Angabe einer von vier Stufen zugeordnet. Gesperrte Seiten (PubMed Central, Nature, MDPI) wurden über die offene Schnittstelle von Europe PMC gelesen.

### 9.1 Im Volltext gelesen

- **Messung:** Miller 2022, Bellenger 2021 mit Korrektur, Dial 2025, Moghaddam 2025, Van Oost 2025, Peltola 2012, Shaffer & Ginsberg 2017, Shaffer 2020, Munoz 2015, Billman 2013, Herzig 2017, Voss 2015, Quer 2020, Miller 2020 (Atemfrequenz), Costa 2019, Mishica 2022
- **Schlaf:** van Hees 2015, van Hees 2018, Patterson 2023, Perez-Pozuelo 2022, Phillips 2017, Lunsford-Avery 2018, Windred 2024, Ohayon 2017, Watson 2015, Miller 2021, Schyvens 2025, Walch 2019, Birrer 2024, Ohayon 2004
- **Belastung:** WHO 2020 (Bull), Ekelund 2019, Warner 2025, Clemente 2025, Shaw 2020, Kasiak 2023, Gabbett 2016, Shcherbina 2017, Phillips 2025 (nicht begutachtet)
- **Erholung:** Buchheit 2014, Nuuttila 2022 (Trainingsstudie), Manresa-Rocamora 2021, Carrasco-Poyatos 2020, Alavi 2022, Pietilä 2018, Leota 2025, Faust 2020, de Jager 2026, Natarajan 2021, Charlton 2016
- **Aktivierung:** Presby 2023, Martinez 2022, Rosenbach 2025, van de Ven 2024, Kim 2018, Castaldo 2015, Verkuil 2016, Brown 2020, Teisala 2014

**Stichprobe:** Zwölf Kernangaben wurden zusätzlich direkt in den heruntergeladenen Volltexten nachgeschlagen und stimmen, darunter die Schritte des Schlaffenster-Verfahrens, die Regel für den Ruhepuls, die Grenze von ± 0,5 Standardabweichungen und die TRIMP-Konstanten.

### 9.2 Nur als Zusammenfassung (Abstract) gelesen

Miller 2020 (Schlaf), Berryhill 2020, Lee 2025, Hirshkowitz 2015, Yin 2017, Van Dongen 2003, Kitamura 2016, Huang 2020, Cribb 2023, Fischer 2021, Boulos 2019, Beattie 2017, Fonseca 2017 und 2020, Radha 2019, Tanaka 2001, Nes 2013, Boudet 2002, Peters 2021, Swain & Leutholtz 1997, Arem 2015, Stamatakis 2022, Wallace 2014, García-Ramos 2015, Manzi 2009, Lucia 2003, Stagno 2007, Impellizzeri 2020, Wang 2020, Foster 1998, Hellard 2006, Keytel 2005, Mifflin 1990, Cole 1999, Plews 2014, Nuuttila 2022 (Wiederholbarkeit), Düking 2021, Mishra 2020, Doherty 2025, Schäfer & Vagedes 2013, Menghini 2019, Lipponen & Tarvainen 2019, Vaessen 2021, Siepe 2025, Pieper 2007 und 2010, Schwerdtfeger & Gerteis 2014, Tutunji 2023, Stanley 2013, Waaler 1991, Myrtek 1999, Hall 2004, Brosschot 2007.

### 9.3 Aus zweiter Hand

Diese Angaben stammen nicht aus der Originalarbeit, sondern aus einer anderen Arbeit, die sie wörtlich zitiert. **Vor der Umsetzung im Code am Original prüfen.**

| Angabe | Original | gelesen in |
|---|---|---|
| TRIMP-Formel und Konstanten für Männer und Frauen | Banister 1991 (Buchkapitel) | Shaw 2020 |
| Zonengrenzen in Prozent der Herzfrequenzreserve | Garber 2011 (ACSM) | Cantelon & Giles 2021 |
| „2 Minuten moderat zählen wie 1 Minute intensiv“ | US-Leitlinie 2018 | Seite der CDC |
| Koeffizienten der Kalorienformel | Keytel 2005 | Chiu 2022 und Poulianiti 2019, übereinstimmend |
| Normalbereich ± 0,5 Standardabweichungen | Plews 2012 | Carrasco-Poyatos 2020, Manresa-Rocamora 2021, Nuuttila 2022 |
| Konstanten der Artefakt-Erkennung (5,2 / 91 / 11) | Lipponen & Tarvainen 2019 | frei verfügbare Beschreibungen des Verfahrens |
| Schlafdauer „nicht empfohlen“ unter 6 und über 10 Stunden | Hirshkowitz 2015 | Mitteilung der National Sleep Foundation |
| Punktwerte nach Edwards, Gewichte nach Stagno | Edwards 1993, Stagno 2007 | Shaw 2020, Miguel 2021 |
| Mittelwert und Spanne der RMSSD in Studien | Nunan 2010 | Shaffer & Ginsberg 2017 |

### 9.4 Nicht geklärt

- Ob das Schlaffenster-Verfahren mit einer Lagemessung pro Sekunde funktioniert. Alle Studien nutzten 50 bis 100 Messungen pro Sekunde.
- Ob die Standardabweichung im Normalbereich der HRV über einzelne Nächte oder über die 7-Tage-Mittel zu rechnen ist.
- Der Schätzfehler der Maximalpuls-Formel in der Originalarbeit von Tanaka. Die 9 bis 10 Schläge/min stammen aus der Nachprüfung von Kasiak 2023.
- Eine Prüfung des WHOOP 4.0 gegen ein klinisches EKG wurde nicht gefunden.
- Eine geprüfte Schwelle für „erhöhte Aktivierung“ am Tag wurde nicht gefunden.
- Ein geprüftes Verfahren für Schlafbedarf oder Schlafschuld aus Armbanddaten wurde nicht gefunden.
- Ein geprüftes Verfahren mit festen Regeln für Schlafphasen wurde nicht gefunden.

### 9.5 Mögliche Interessenkonflikte

- Presby 2023 wurde von Angestellten von WHOOP verfasst. Berryhill 2020 und Leota 2025 entstanden mit WHOOP.
- Miller 2020 bis 2022 und Bellenger 2021 stammen aus einem Labor, das von WHOOP gefördert wird.
- Lipponen und Tarvainen sind Gründer von Kubios.
- Phillips 2025 stammt von Google und ist nicht begutachtet.

### 9.6 Übertragbarkeit

- Mehrere Studien prüfen ältere WHOOP-Generationen oder Geräte anderer Hersteller.
- Die Studien zur Trainingsbelastung und zur Steuerung nach HRV stammen aus dem Leistungssport.
- Die Zusammenhänge mit Sterblichkeit und Erkrankungen sind Beobachtungen an großen Gruppen. Sie belegen keine Ursache und sagen nichts über den Einzelnen.

### 9.7 Korrekturen gegenüber der Fassung vom 06.12.2026

| Thema | vorher | jetzt |
|---|---|---|
| Genauigkeit von Puls und HRV | Bellenger 2021 zugeschrieben | stammt aus Miller 2022 (WHOOP 3.0, 53 Personen). Für das 4.0 gibt es Dial 2025 gegen Brustgurt |
| Schlaffenster nach van Hees 2018 | „Einschlafzeit im Mittel 31 bis 35 min daneben“ | das ist der mittlere Fehler. Die mittlere Abweichung liegt bei 0 bis −20 min |
| Miller 2021 | Zeitschrift Sensors | Zeitschrift Biosensors, 6 Personen |
| Schlafeffizienz zu hoch | eigene Überschlagsrechnung, etwa 4 Punkte | gemessen: 4,1 Punkte (Schyvens 2025), 4,7 Punkte (Lee 2025) |
| Regelmäßigkeit und Sterblichkeit | 20 bis 48 % niedrigeres Risiko | 20 bis 30 % nach Bereinigung, 28 bis 48 % ohne |
| Tiefschlaf und Alter | −3 Prozentpunkte pro Jahrzehnt, REM −2 | Tiefschlaf etwa −2. Die 3 % betreffen die Schlafeffizienz. Boulos 2019 findet keinen gesicherten Effekt |
| Normalbereich der HRV | „kein belegter Schwellenwert gefunden“ | Mittelwert ± 0,5 Standardabweichungen über 28 Tage |
| Ruhepuls der Nacht | niedrigster 5-Minuten-Wert | Mittelwert der Nacht, dazu die Regel +3 / +4 Schläge/min |
| HRV der Nacht | Median der Fenster | Mittelwert der Fenster, ohne Gewichtung des Tiefschlafs |
| Kim 2018 | Metaanalyse | Übersichtsarbeit ohne gemeinsame Auswertung. Die Metaanalyse ist Castaldo 2015 |
| Rosenbach 2025 | kein Zusammenhang mit berichtetem Stress | kein Zusammenhang mit einem Fragebogen zum letzten Monat. Mit dem momentanen Stress hängt nur der Puls zusammen |
| van de Ven 2024 | Alltagsstudie | Laborstudie |
| Presby 2023 | Angestellte von WHOOP als Teilnehmer | 1.778 Nutzer, Angestellte als Autoren |
| Aktivierung | Puls und HRV gewichtet | der Puls trägt den Wert, HRV nur ergänzend |
| Ausblenden nach Training | 3 Stunden | 3,5 Stunden, Rest des Tages markiert |
| Maximalpuls für Frauen | offen | dieselbe Formel. Die abweichende Formel von Gulati stammt aus klinischen Tests |
| Ruhepuls für die Zonen | nicht festgelegt | Ruhepuls im Wachen, weil der Schlafwert die Zonen zu früh beginnen lässt |
| Kalorien | Stufe eingeschränkt | Stufe schwach, Formel nach Keytel nur bei Belastung |
| Manzi 2009 | Link führte zu einer anderen Arbeit | berichtigt |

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
- Beattie 2017, Fonseca 2017 und 2020, Radha 2019: Modelle zur Phasenerkennung, nur als Zusammenfassung gelesen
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
- Bull et al. 2020, BJSM: [Bewegungsempfehlungen der WHO](https://doi.org/10.1136/bjsports-2020-102955)
- Arem et al. 2015, JAMA Internal Medicine: [Bewegung und Sterblichkeit](https://doi.org/10.1001/jamainternmed.2015.0533)
- Ekelund et al. 2019, BMJ: [gemessene Bewegung und Sterblichkeit](https://doi.org/10.1136/bmj.l4570)
- Stamatakis et al. 2022, Nature Medicine: [kurze intensive Phasen im Alltag](https://doi.org/10.1038/s41591-022-02100-x)
- Gabbett 2016, BJSM: [Verhältnis von akuter zu chronischer Last](https://doi.org/10.1136/bjsports-2015-095788)
- Impellizzeri et al. 2020: [Kritik daran](https://doi.org/10.1123/ijspp.2019-0864)
- Wang et al. 2020, Sports Medicine: [weitere Kritik](https://doi.org/10.1007/s40279-020-01280-1)
- Foster 1998: [Monotonie und Strain](https://pubmed.ncbi.nlm.nih.gov/9662690/)
- Hellard et al. 2006: [Grenzen des Fitness-Ermüdungs-Modells](https://doi.org/10.1080/02640410500244697)
- Frey et al. 2026, Frontiers in Sports and Active Living: WHOOP Strain und Belastungsempfinden

### Erholung

- Plews et al. 2012: [HRV bei Ausdauersportlern, Normalbereich](https://doi.org/10.1007/s00421-012-2354-4)
- Plews et al. 2014: Mindestzahl an Messungen pro Woche, nur als Zusammenfassung gelesen
- Buchheit 2014: [Trainingszustand über Pulsmaße beurteilen](https://doi.org/10.3389/fphys.2014.00073)
- Nuuttila et al. 2022, IJSPP: [Wiederholbarkeit von Nachtpuls und Nacht-HRV](https://doi.org/10.1123/ijspp.2022-0145)
- Nuuttila et al. 2022, MSSE: [Training nach nächtlicher HRV vom Handgelenk](https://doi.org/10.1249/mss.0000000000002968)
- Carrasco-Poyatos et al. 2020: [Studienprotokoll mit der Regel ± 0,5 Standardabweichungen](https://doi.org/10.3390/ijerph17155465)
- Manresa-Rocamora et al. 2021: [Metaanalyse zu HRV-gesteuertem Training](https://doi.org/10.3390/ijerph181910299)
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
- Mifflin et al. 1990: [Grundumsatz](https://doi.org/10.1093/ajcn/51.2.241)
- Shcherbina et al. 2017: [Genauigkeit von Armbändern bei Puls und Kalorien](https://doi.org/10.3390/jpm7020003)
- Cole et al. 1999, NEJM: [Puls-Erholung nach Belastung](https://doi.org/10.1056/NEJM199910283411804)

### Angaben von WHOOP

- [Schlaf-Kennzahlen](https://whoop.com/thelocker/everything-to-know-about-sleep)
- [So funktioniert Strain](https://www.whoop.com/us/en/thelocker/how-does-whoop-strain-work-101/)
- [So funktioniert Recovery](https://whoop.com/thelocker/how-does-whoop-recovery-work-101)
- [Stress Monitor](https://www.whoop.com/ca/en/thelocker/introducing-stress-monitor-a-new-way-to-monitor-manage-stress/)
