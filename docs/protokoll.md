# Bluetooth-Protokoll des WHOOP 4.0

Stand 19.12.2026. Das Wissen stammt aus den Mitschnitten von bWanShiTong/reverse-engineering-whoop-post, aus der Doku von johnmiddleton12/wearable und aus dem eigenen Verbindungstest (Phase 1) sowie dem Feld-Check der Rohdaten. wearable hat keine Lizenz. Übernommen ist nur Protokollwissen, der Code hier ist eigenständig geschrieben.

Legende:
- ✅ von beiden Quellen bestätigt
- 🟢 am eigenen Gerät bestätigt: WHOOP 4.0, iOS 18.7, Phase 1 am 06.12.2026 mit der früheren Web-App in Bluefy 3.9.3, oder im Feld-Check am 19.12.2026 mit Exporten der iOS-App ([feldcheck.md](feldcheck.md))
- 🔸 nur aus wearable, noch nicht geprüft

## GATT

| Zweck | UUID | |
|---|---|---|
| Service | `61080001-8d6d-82b8-614a-1c8cb0f8dcc6` | 🟢 |
| Befehle schreiben | `61080002-…` | 🟢 |
| Antworten (Notify) | `61080003-…` | 🟢 |
| Events (Notify) | `61080004-…` | 🟢 |
| Daten (Notify) | `61080005-…` | 🟢 |
| Standard-Akku | `0x180F` / `0x2A19` | 🟢 lesbar, aber **unzuverlässig**: 10 % bei tatsächlich 99,7 % |

Das Armband erschien in Phase 1 im Auswahldialog von Web Bluetooth als `WHOOP <Seriennummer>`. 🟢

**Gekoppelt wird über einen bestätigten Schreibzugriff** (`writeValueWithResponse`) auf `…0002` mit `GET_BATTERY_LEVEL` (26). iOS zeigt dabei keinen eigenen Kopplungsdialog. Der Schreibzugriff war nach 0,7 s bestätigt. 🟢

## Frame

```
AA | len u16 LE | crc8 | type | seq | cmd | payload … | crc32 LE
```

- `len` = Länge von type, seq, cmd und payload plus 4 Bytes CRC32. Der ganze Frame ist 4 + len Bytes lang. ✅ 🟢
- CRC8: Polynom `0x07`, Startwert 0, nur über die beiden Längenbytes. ✅ 🟢
- CRC32: zlib, über type, seq, cmd und payload. ✅ 🟢
- Große Frames sollen in Fragmenten von ca. 244 B kommen, nur das erste beginnt mit `AA`. 🔸 Phase 1 hat das nicht gemessen, die Datensätze vom Typ 47 sind nur rund 110 B groß. Ab 0.2.0 stehen die Zähler des Reassemblers im Messprotokoll.

## Pakettypen

| Typ | Bedeutung |
|---|---|
| 35 | Befehl (App → Armband) |
| 36 | Antwort auf einen Befehl, `cmd` = Befehlsnummer |
| 40 | Realtime |
| 43 | Realtime-Rohdaten |
| 47 | Historische Daten 🟢 |
| 48 | Event 🟢 |
| 49 | Metadata, `cmd` = Metadata-Typ 🟢 |
| 50 | Firmware-Logs als Text, kommen beim Download mit 🟢 |

## Antworten (Typ 36)

Payload-Byte 0 wiederholt die `seq` des Befehls, Byte 1 ist der Status (`01` = ok), danach folgen die Daten. 🟢 Beispiel für die Akku-Antwort: `07 01 e5 03 …` → seq 7, ok, 0x03e5 = 997 → 99,7 %.

## Befehle, die die App sendet (Whitelist)

| Nr. | Name | Payload | Zweck |
|---|---|---|---|
| 26 | GET_BATTERY_LEVEL | `00` | Koppeln und Akku. u16 an Payload-Offset 2, geteilt durch 10. 🟢 |
| 35 | GET_HELLO_HARVARD | `00` | Begrüßung. Die Antwort enthält unter anderem die Seriennummer als Text. 🟢 |
| 76 | GET_ADVERTISING_NAME_HARVARD | `00` | Name 🟢 |
| 10 | SET_CLOCK | Unix u32 LE + 5 × `00` | Uhrzeit setzen ✅, bei jeder Verbindung im Handshake. Antwortet mit Status `01` und stellt die Uhr. 🟢 Die frühere Form mit 4 × `00` **antwortete nie und stellte die Uhr nicht** 🟢, die frühere Web-App sandte sie bis zuletzt. Siehe [Uhrzeit des Armbands](#uhrzeit-des-armbands). |
| 63 | SEND_R10_R11_REALTIME | `00` | stoppt den Realtime-Rohdatenstrom 🟢. Beim Download kam danach kein Typ 43 mehr. |
| 34 | GET_DATA_RANGE | `00` | Umfang der gespeicherten Daten. Enthält unter anderem den aktuellen Lese-Cursor, der dem Trim-Wert des nächsten Blockendes entspricht. 🟢 |
| 22 | SEND_HISTORICAL_DATA | `00` | startet den Download ✅ 🟢 |
| 23 | HISTORICAL_DATA_RESULT | `01` + 8 Bytes | Quittung, **löscht den Block auf dem Armband**. Danach folgt der nächste Block, der Trim-Wert steigt. 🟢 |
| 20 | ABORT_HISTORICAL_TRANSMITS | `00` | bricht den Download ab, ohne zu löschen. Der nächste Download beginnt wieder beim selben Block. 🟢 |

Andere Befehle gibt es im `enum Command` (`ios/Packages/BandKit/Sources/BandKit/Commands.swift`) gar nicht. Bewusst nie gesendet: 25 Force Trim (löscht den Verlauf), 29 Reboot, 32 Power Cycle, 36–38/83/142–144 Firmware, 45 BLE-DFU, 96 High-Freq-Sync (liefert laut wearable keine Daten).

## Handshake

Genau **einmal pro Verbindung**, laut wearable bricht mehrfaches Senden den Download ab. 🔸 Einmal gesendet, klappt er. 🟢

1. Benachrichtigungen auf `…0003`, `…0004`, `…0005` einschalten (klappte schon vor dem Koppeln 🟢)
2. Bestätigter Schreibzugriff mit 26 → Kopplung
3. 35 → 76 → 10 → 63 → 34 → 26
4. 1,5 s warten
5. 22 `[00]`

Vom Verbinden bis „bereit“ vergingen 8,3 s, davon 1,8 s GATT-Verbindung. Den Rest machen hauptsächlich die 2,5 s Wartezeit auf die fehlende Antwort von SET_CLOCK und die 1,5 s Pause aus.

## Download

```
22 [00]
  → Metadata 1  HISTORY_START
  → Datenframes (Typ 47, außerdem 48 und 50)
  → Metadata 2  HISTORY_END
  → Quittung 23 = [01] + Frame-Bytes 17 bis 24          (bestätigter Schreibzugriff)
  → … nächster Block …
  → Metadata 3  HISTORY_COMPLETE
```

- HISTORY_END-Payload: `unix u32 | subsec u16 | unbekannt u32 | trim u32 | u32 …`. Die Quittungsbytes sind Payload-Offset 10 bis 17, also Frame-Offset 17 bis 24. 🟢
- Ein Block mit Daten enthält rund 50 Datensätze. Blöcke nur mit Firmware-Logs (Typ 50) sind ebenfalls häufig. 🟢
- **Erst speichern, dann quittieren.** Nach der Quittung gibt das Armband den Block frei.
- **Außerhalb eines Downloads** speichert die App höchstens 120 Pakete pro Minute (eigene Festlegung). Nach dem Handshake, der den Realtime-Strom stoppt, kommen dort nur Ereignisse. Antworten auf Befehle, auf die die App gerade wartet, zählen nicht mit. So geht auch keine Antwort verloren, wenn vor dem Ende des Handshakes noch der Realtime-Strom läuft. Was über der Grenze liegt, wird weder gespeichert noch verarbeitet und im Messprotokoll als `droppedOutsideDownload` gezählt. So kann ein fremdes Gerät die Datenbank nicht füllen.
- **Ohne Quittung lässt sich nur der erste Block lesen.** Abbrechen und neu starten liefert immer wieder denselben Block. 🟢
- Durchsatz in Phase 1 mit Bluefy: konstant **etwa 7,1–7,5 KB/s**, rund 65 Datensätze pro Sekunde. Die iOS-App ist gleich schnell. 🟢

## Historische Datensätze (Typ 47)

Frame-Offsets: Zeit (Unix u32 LE) an 11 ✅ 🟢, Puls an 21 ✅ 🟢, Anzahl RR an 22 ✅ 🟢, RR-Intervalle (u16 LE, ms) ab 23 ✅ 🟢 (Werte plausibel, Eignung für die HRV noch offen), Lage als 3 × float32 LE in g an 40, 44 und 48 🟢. Die Bytes 56 bis 67 sind eine exakte Kopie der Bytes 40 bis 51. 🟢

Das Feld `seq` gibt die Formatversion an. Beim eigenen Gerät ist das Version 24. 🟢 Rund 114 Bytes pro Datensatz inklusive Übertragung, etwa ein Datensatz pro Sekunde. 🟢 Laut wearable liegt bei Version 24 der Hautkontakt an 55 und die Rohwerte für SpO2, Temperatur und Atmung ab 68. 🔸 Byte 55 fällt beim eigenen Gerät aber nie mit Puls 0 zusammen und taugt so nicht als Hautkontakt. 🟢 Byte 77 ist fast immer 1, selten 0, die Bedeutung ist unbekannt.

Etwa alle 20 Minuten schickt das Armband für rund eine Minute zusätzlich Datensätze der **Version 25** mit 84 statt 104 Bytes und denselben Zeitstempeln wie Version 24. An 21 und 22 stehen dort weder Puls noch RR-Anzahl, der Inhalt ist unbekannt. 🟢 Die App wertet nur Version 24 aus. Rund 4 % der Sekunden kommen außerdem in Version 24 doppelt und mit verschiedenem Inhalt, die Ursache ist offen. 🟢

Am Ladegerät zeichnet das Armband offenbar nichts auf, und der erste Datensatz danach hat Puls 0. 🟢 Abgelegt zeichnet es ebenfalls nichts auf: Während einer Lücke von gut einer Stunde brachten zwei Downloads keinen Datensatz, und Puls 0 kommt in Version 24 praktisch nicht vor. 🟢 Die Tragezeit ergibt sich damit aus den Lücken. Einzelheiten in [feldcheck.md](feldcheck.md).

## Ereignisse (Typ 48)

Aufbau wie bei den anderen Frames, `cmd` ist die Ereignisnummer, die Zeit (Unix u32 LE) steht an Frame-Offset 8. 🟢 Ereignisse kommen live auf `…0004` und gespeichert im Download.

| Nr. | Bedeutung |
|---|---|
| 3 | Akkustand, u16 LE an Frame-Offset 17, geteilt durch 10 🟢 |
| 11 | Verbindung aufgebaut 🟢 |
| 12 | Verbindung getrennt 🟢 |
| 13 | Uhr verloren 🟢 |
| 15 | Start des Armbands 🟢 |
| 16 | Uhr gestellt, mit der neuen Zeit 🟢 |

11 und 12 fallen bis auf wenige Sekunden mit Beginn und Ende der Sitzungen der App zusammen, mit einer Ausnahme am 06.12. (siehe Uhrzeit). Die Namen von 13, 15 und 16 stammen aus wearable, der Ablauf am eigenen Gerät passt dazu. Die übrigen Nummern sind ungeklärt.

## Uhrzeit des Armbands

Ein Armband ohne gültige Uhrzeit zeichnet **keine Biometrie** auf, wie wearable es beschreibt. 🟢 Beim eigenen Gerät stand die Uhr zweimal auf 1971, beide Male nach leerem Akku: am 06.12. nach Monaten ohne Laden und am 19.12. Am 19.12. brachten 96 Blöcke nur Konsolenlogs, Ereignisse und Metadaten, keinen einzigen Datensatz. 🟢

**Verlust:** In der Nacht zum 18.12. meldete das Armband 0,1 % Akku und ging aus. Am 19.12. startete es am Ladegerät neu (Ereignis 15), meldete 18 Sekunden später den Verlust der Uhr (13) und zählte ab dem 01.01.1971, 00:00 UTC (Unix 31.536.000). 🟢 Diese Uhr steht in der Antwort auf GET_HELLO_HARVARD an Payload-Offset 8 (u32 LE). 🟢 Im Speicher stempelt das Armband Ereignisse und Logs dagegen mit der zuletzt bekannten Zeit plus der Zeit seit dem Start. Am Abend des 19.12. trugen sie deshalb Zeiten vom Vormittag des 18.12., und die Zeitstempel in der Antwort auf GET_DATA_RANGE liefen von dort in Echtzeit weiter. Sie zeigen weder die echte Zeit noch das Ende der Aufzeichnung. 🟢

**Stellen:** Wird die Uhr gestellt, schreibt das Armband Ereignis 16 mit der neuen Zeit. In allen Exporten kam es genau einmal vor: am 06.12., fünf Sekunden nachdem sich ein Gerät verbunden hatte, das zu keiner Sitzung der App gehörte. Es war zweimal kurz verbunden, in dieser Zeit stieg auch der Trim-Wert ohne Quittung der App. Ab diesem Moment zeichnete das Armband wieder auf. 🟢 Vermutlich war es die offizielle WHOOP-App: Laut [phase-1-verbindungstest.md](phase-1-verbindungstest.md) war sie damals noch auf dem iPhone installiert, nur geschlossen.

**Die 8-Byte-Form stellt die Uhr nicht:** Bis zum 19.12.2026 schickte die App im Handshake Unix u32 LE + 4 × `00`, also 8 Bytes. Darauf kam nie eine Antwort und nie Ereignis 16. Am 06.12. stand die Uhr nach dem SET_CLOCK der Web-App beim folgenden Download noch auf 1971. Am 19.12. blieb sie dort, in derselben Verbindung 25 Minuten lang und nach neuem Verbinden. 🟢 Solange die Uhr stimmte, fiel das nicht auf.

**Andere Projekte:** [poop](https://docs.rs/crate/poop/0.0.2) (Rust) kennt für das WHOOP 4.0 zwei Formen von Befehl 10: Unix u32 LE mit 4 oder mit 5 × `00`, also 8 oder 9 Bytes. Bei manchen Armbändern greife nur eine davon, man solle die Uhr deshalb zurücklesen, statt der Antwort zu trauen. [gowhoop](https://github.com/cs-balazs/gowhoop) (Go) schickt die 9-Byte-Form. Am eigenen Gerät greift nur die 9-Byte-Form. 🟢 Laut [noop, Issue 324](https://github.com/ryanbr/noop/issues/324) übernimmt das Armband nach vollständigem Aus- und Einschalten wieder eine richtige Zeit, belegt ist das dort nicht. Zu den eigenen Daten passt es nicht: Der Neustart nach leerem Akku war genau der Moment, in dem die Uhr auf 1971 fiel.

Seitdem schickt die iOS-App bei jeder Verbindung die 9-Byte-Form. Die frühere Web-App sandte bis zuletzt die 8-Byte-Form. Da jede Verbindung den Handshake durchläuft, bekommt das Armband die Zeit auch nach dem Start der App, nach einem Neustart durch iOS und nach einem leeren Akku, sobald es wieder verbunden ist.

**Die 9-Byte-Form stellt die Uhr:** Mit dem ersten Build, der sie sendet, zeichnete das Armband am Abend des 19.12. wieder auf. Beim Verbinden eine Minute später zeigte die HELLO-Antwort schon die richtige Zeit, und SET_CLOCK antwortete zum ersten Mal, mit Status `01` (Payload `seq 01 00 00 00`). Auch die Zeitstempel in der Antwort auf GET_DATA_RANGE stimmten wieder. 🟢 Ereignis 16 aus diesem Moment ist noch in keinem Export geprüft.

Die App prüft die Zeitstempel (nicht vor 2021, nicht in der Zukunft) und warnt nur. Ein Reboot bleibt gesperrt.
