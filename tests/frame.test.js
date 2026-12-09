import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  crc8, crc32, buildFrame, parseFrame, announcedFrameSize, toHex, fromHex, PacketType,
} from '../app/js/protocol/frame.js';

const ascii = (s) => Array.from(s, (c) => c.charCodeAt(0));

test('crc8 liefert den Prüfwert von CRC-8 (Poly 0x07)', () => {
  assert.equal(crc8(ascii('123456789')), 0xf4);
});

test('crc8 passt zum Kopf eines echten Mitschnitts (Länge 0x0784)', () => {
  assert.equal(crc8([0x84, 0x07]), 0xf7);
});

test('crc32 liefert den zlib-Prüfwert', () => {
  assert.equal(crc32(ascii('123456789')), 0xcbf43926);
});

test('buildFrame baut GET_BATTERY_LEVEL korrekt auf', () => {
  const frame = buildFrame(PacketType.COMMAND, 1, 26, [0x00]);
  // len = 3 (type, seq, cmd) + 1 payload + 4 crc32 = 8
  assert.equal(frame.length, 12);
  assert.equal(frame[0], 0xaa);
  assert.equal(frame[1] | (frame[2] << 8), 8);
  assert.equal(frame[3], crc8([8, 0]));
  assert.deepEqual([...frame.subarray(4, 8)], [35, 1, 26, 0]);
  const tail = new DataView(frame.buffer).getUint32(8, true);
  assert.equal(tail, crc32([35, 1, 26, 0]));
});

test('parseFrame liest einen gebauten Frame zurück', () => {
  const frame = buildFrame(PacketType.COMMAND, 200, 10, [1, 2, 3, 4, 0, 0, 0, 0]);
  const parsed = parseFrame(frame);
  assert.equal(parsed.type, 35);
  assert.equal(parsed.seq, 200);
  assert.equal(parsed.cmd, 10);
  assert.deepEqual([...parsed.payload], [1, 2, 3, 4, 0, 0, 0, 0]);
});

test('parseFrame erkennt beschädigte Frames', () => {
  const frame = buildFrame(PacketType.COMMAND, 1, 26, [0x00]);
  const broken = frame.slice();
  broken[7] ^= 0xff;
  assert.throws(() => parseFrame(broken), /CRC32/);
  const badHeader = frame.slice();
  badHeader[3] ^= 0xff;
  assert.throws(() => parseFrame(badHeader), /Frame-Kopf/);
  assert.throws(() => parseFrame(frame.subarray(0, 10)), /Frame-Länge/);
});

test('announcedFrameSize verwirft Daten ohne Startbyte', () => {
  assert.equal(announcedFrameSize([0x00, 0x08, 0x00, crc8([8, 0])]), null);
  assert.equal(announcedFrameSize([0xaa, 0x08, 0x00, crc8([8, 0])]), 12);
});

test('toHex und fromHex sind umkehrbar', () => {
  const bytes = Uint8Array.from([0, 1, 0xab, 0xff]);
  assert.equal(toHex(bytes), '0001abff');
  assert.deepEqual(fromHex('0001abff'), bytes);
});
