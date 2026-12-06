# Bluetooth-Protokoll des WHOOP 4.0

Stand 06.12.2026. Das Wissen stammt aus den Mitschnitten von bWanShiTong/reverse-engineering-whoop-post und aus der Doku von johnmiddleton12/wearable. wearable hat keine Lizenz. Übernommen ist nur Protokollwissen, der Code hier ist eigenständig geschrieben.

Legende: ✅ von beiden Quellen bestätigt · 🔸 nur aus wearable, am eigenen Gerät noch nicht geprüft (Phase 1 prüft das).

## GATT

| Zweck | UUID | |
|---|---|---|
| Service | `61080001-8d6d-82b8-614a-1c8cb0f8dcc6` | 🔸 |
| Befehle schreiben | `61080002-…` | 🔸 |
| Antworten (Notify) | `61080003-…` | 🔸 |
| Events (Notify) | `61080004-…` | 🔸 |
| Daten (Notify, fragmentiert) | `61080005-…` | 🔸 |
| Standard-Akku | `0x180F` / `0x2A19` | 🔸 |

Ohne Kopplung liefern die eigenen Kanäle nichts. **Gekoppelt wird über einen bestätigten Schreibzugriff** (`writeValueWithResponse`) auf `…0002`. Dafür nehmen wir `GET_BATTERY_LEVEL` (26). Das System zeigt dabei keinen Dialog („just works“). 🔸

## Frame

```
AA | len u16 LE | crc8 | type | seq | cmd | payload … | crc32 LE
```

- `len` = Länge von type, seq, cmd und payload plus 4 Bytes CRC32. Der ganze Frame ist 4 + len Bytes lang. ✅
- CRC8: Polynom `0x07`, Startwert 0, nur über die beiden Längenbytes. ✅
- CRC32: zlib, über type, seq, cmd und payload. ✅
- Große Frames (Daten, ca. 1920 B) kommen in Fragmenten von ca. 244 B. Nur das erste Fragment beginnt mit `AA`, zusammengesetzt wird über die Länge. 🔸

## Pakettypen

| Typ | Bedeutung |
|---|---|
| 35 | Befehl (App → Armband) |
| 36 | Antwort auf einen Befehl, `cmd` = Befehlsnummer |
| 40 | Realtime |
| 43 | Realtime-Rohdaten |
| 47 | Historische Daten |
| 48 | Event |
| 49 | Metadata, `cmd` = Metadata-Typ |

## Befehle, die die App sendet (Whitelist)

| Nr. | Name | Payload | Zweck |
|---|---|---|---|
| 26 | GET_BATTERY_LEVEL | `00` | Koppeln und Akku. Antwort: u16 an Payload-Offset 2, geteilt durch 10. Den ersten Wert nach dem Verbinden verwerfen. 🔸 |
| 35 | GET_HELLO_HARVARD | `00` | Begrüßung wie die WHOOP-App 🔸 |
| 76 | GET_ADVERTISING_NAME_HARVARD | `00` | Name 🔸 |
| 10 | SET_CLOCK | Unix u32 LE + 4 × `00` | Uhrzeit setzen ✅ (8 Bytes) |
| 63 | SEND_R10_R11_REALTIME | `00` | stoppt den Realtime-Rohdatenstrom, der sonst Bluetooth-Bandbreite frisst 🔸 |
| 34 | GET_DATA_RANGE | `00` | Umfang der gespeicherten Daten 🔸 |
| 22 | SEND_HISTORICAL_DATA | `00` | startet den Download ✅ (leere Payload liefert nichts) |
| 23 | HISTORICAL_DATA_RESULT | `01` + 8 Bytes | Quittung, **löscht den Block auf dem Armband** 🔸 |
| 20 | ABORT_HISTORICAL_TRANSMITS | `00` | bricht den Download ab, ohne zu löschen 🔸 |

Jeder andere Befehl wird in `app/js/protocol/commands.js` verweigert. Bewusst nie gesendet: 25 Force Trim (löscht den Verlauf), 29 Reboot, 32 Power Cycle, 36–38/83/142–144 Firmware, 45 BLE-DFU, 96 High-Freq-Sync (liefert laut wearable keine Daten).

## Handshake

Genau **einmal pro Verbindung**. Mehrfaches Senden bricht laut wearable den Download ab. 🔸

1. Benachrichtigungen auf `…0003`, `…0004`, `…0005` einschalten
2. Bestätigter Schreibzugriff mit 26 → Kopplung
3. 35 → 76 → 10 → 63 → 34 → 26 (Akku jetzt aktuell)
4. 1,5 s warten
5. 22 `[00]`

## Download

```
22 [00]
  → Metadata 1  HISTORY_START
  → Datenframes (Typ 47, außerdem 43/48/50)
  → Metadata 2  HISTORY_END
  → Quittung 23 = [01] + Frame-Bytes 17 bis 24          (bestätigter Schreibzugriff)
  → … nächster Block …
  → Metadata 3  HISTORY_COMPLETE
```

- HISTORY_END-Payload: `unix u32 | subsec u16 | unbekannt u32 | trim u32 | u32 …`. Die Quittungsbytes sind Payload-Offset 10 bis 17, also Frame-Offset 17 bis 24. 🔸
- **Erst speichern, dann quittieren.** Nach der Quittung gibt das Armband den Block frei.
- Probe: nie quittieren, nach dem ersten Blockende Abbruch mit 20. Das ist rein lesend.

## Historische Datensätze (Typ 47)

Frame-Offsets: Zeit (Unix u32 LE) an 11 ✅, Puls an 21 ✅, Anzahl RR an 22 ✅, RR-Intervalle (u16 LE, ms) ab 23 ✅. Das Feld `seq` gibt die Formatversion an, beim 4.0 laut wearable Version 24 mit Lage ab Offset 40, Hautkontakt an 55 und Rohwerten für SpO2, Temperatur und Atmung ab 68. 🔸

## Uhrzeit des Armbands

Laut wearable zeichnet ein Armband ohne gültige Uhrzeit **keine Biometrie** auf. Das kann passieren, wenn es lange mit keiner App verbunden war. Die App prüft deshalb die Zeitstempel (nicht vor 2021, nicht in der Zukunft) und warnt nur. Ein Reboot zum Übernehmen der Uhrzeit ist bewusst gesperrt.
