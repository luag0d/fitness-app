import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildFrame, parseFrame, PacketType } from '../app/js/protocol/frame.js';
import {
  Command, buildCommand, setClockPayload, historyAckPayload,
} from '../app/js/protocol/commands.js';
import {
  MetaType, metaType, parseHistoryEnd, parseHistoricalHeader, parseBatteryResponse,
  clockPlausibility,
} from '../app/js/protocol/metadata.js';

test('buildCommand baut freigegebene Commands', () => {
  const frame = parseFrame(buildCommand(Command.GET_BATTERY_LEVEL, 7));
  assert.equal(frame.type, PacketType.COMMAND);
  assert.equal(frame.cmd, 26);
  assert.deepEqual([...frame.payload], [0]);
});

test('buildCommand verweigert alles außerhalb der Whitelist', () => {
  // 25 Force Trim, 29 Reboot, 32 Power Cycle, 36 Firmware, 45 BLE-DFU, 96 High-Freq-Sync,
  // 142 Firmware (neu): dürfen nie gesendet werden
  for (const cmd of [0, 7, 25, 29, 32, 36, 45, 96, 142, 255]) {
    assert.throws(() => buildCommand(cmd, 1), /nicht freigegeben/);
  }
});

test('setClockPayload schreibt Unix-Zeit als u32 LE plus vier Nullbytes', () => {
  assert.deepEqual([...setClockPayload(0x6789abcd)], [0xcd, 0xab, 0x89, 0x67, 0, 0, 0, 0]);
});

test('historyAckPayload stellt 0x01 vor die 8 Quittungsbytes', () => {
  const ack = Uint8Array.from([1, 2, 3, 4, 5, 6, 7, 8]);
  assert.deepEqual([...historyAckPayload(ack)], [1, 1, 2, 3, 4, 5, 6, 7, 8]);
  assert.throws(() => historyAckPayload(ack.subarray(0, 4)));
});

test('parseHistoryEnd liest Zeit, Trim und die Quittungsbytes ab Offset 17', () => {
  // payload: unix u32 | subsec u16 | unk u32 | trim u32 | weiteres u32 | Rest
  const payload = new Uint8Array(24);
  const view = new DataView(payload.buffer);
  view.setUint32(0, 1_765_000_000, true);
  view.setUint16(4, 123, true);
  view.setUint32(6, 0xdeadbeef, true);
  view.setUint32(10, 73_184, true);
  view.setUint32(14, 0x01020304, true);
  const frame = parseFrame(buildFrame(PacketType.METADATA, 1, MetaType.HISTORY_END, payload));
  assert.equal(metaType(frame), MetaType.HISTORY_END);
  const end = parseHistoryEnd(frame);
  assert.equal(end.unix, 1_765_000_000);
  assert.equal(end.trim, 73_184);
  assert.deepEqual([...end.ackData], [...payload.subarray(10, 18)]);
});

test('parseHistoryEnd lehnt andere Frames ab', () => {
  const start = parseFrame(buildFrame(PacketType.METADATA, 1, MetaType.HISTORY_START, new Uint8Array(20)));
  assert.throws(() => parseHistoryEnd(start), /Kein HISTORY_END/);
});

test('parseHistoricalHeader liest Zeit an Offset 11 und Puls an Offset 21', () => {
  const payload = new Uint8Array(93);
  new DataView(payload.buffer).setUint32(4, 1_765_000_123, true);
  payload[14] = 58;
  const frame = parseFrame(buildFrame(PacketType.HISTORICAL_DATA, 24, 0, payload));
  assert.deepEqual(parseHistoricalHeader(frame), { unix: 1_765_000_123, heartRate: 58, version: 24 });
});

test('parseBatteryResponse rechnet u16 / 10', () => {
  const frame = parseFrame(buildFrame(PacketType.COMMAND_RESPONSE, 1, 26, [0x0a, 0x01, 0xf5, 0x00]));
  assert.equal(parseBatteryResponse(frame), 24.5);
});

test('clockPlausibility erkennt verlorene und künftige Uhrzeit', () => {
  const now = 1_765_000_000;
  assert.equal(clockPlausibility(now - 3600, now), 'ok');
  assert.equal(clockPlausibility(1_000_000, now), 'zu-alt');
  assert.equal(clockPlausibility(now + 86_400, now), 'in-zukunft');
});
