import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildFrame, PacketType } from '../app/js/protocol/frame.js';
import { Reassembler } from '../app/js/protocol/reassembler.js';

function bigFrame(seq, size = 1920) {
  const payload = new Uint8Array(size - 11);
  for (let i = 0; i < payload.length; i++) payload[i] = (i * 7 + seq) & 0xff;
  return buildFrame(PacketType.HISTORICAL_DATA, seq, 0, payload);
}

function fragments(bytes, size = 244) {
  const out = [];
  for (let i = 0; i < bytes.length; i += size) out.push(bytes.subarray(i, i + size));
  return out;
}

test('setzt Fragmente zu 244 Byte wieder zu Frames zusammen', () => {
  const frames = [];
  const r = new Reassembler((f) => frames.push(f));
  const a = bigFrame(1);
  const b = bigFrame(2);
  for (const part of fragments(a)) r.push(part);
  for (const part of fragments(b)) r.push(part);
  assert.equal(frames.length, 2);
  assert.deepEqual(frames[0].bytes, a);
  assert.deepEqual(frames[1].bytes, b);
  assert.equal(r.stats.droppedBytes, 0);
});

test('liest mehrere kleine Frames aus einer Notification', () => {
  const frames = [];
  const r = new Reassembler((f) => frames.push(f));
  const a = buildFrame(PacketType.COMMAND_RESPONSE, 1, 26, [0x0a, 0x01, 0xf5, 0x00]);
  const b = buildFrame(PacketType.EVENT, 2, 9, [1, 2, 3]);
  const both = new Uint8Array(a.length + b.length);
  both.set(a, 0);
  both.set(b, a.length);
  r.push(both);
  assert.equal(frames.length, 2);
  assert.equal(frames[1].type, PacketType.EVENT);
});

test('verwirft Müll vor dem Startbyte und findet wieder Anschluss', () => {
  const frames = [];
  const r = new Reassembler((f) => frames.push(f));
  r.push(Uint8Array.from([1, 2, 3]));
  r.push(buildFrame(PacketType.COMMAND_RESPONSE, 1, 26, [0]));
  assert.equal(frames.length, 1);
  assert.equal(r.stats.droppedBytes, 3);
});

test('zählt Frames mit falscher CRC32 und arbeitet weiter', () => {
  const frames = [];
  const r = new Reassembler((f) => frames.push(f));
  const broken = buildFrame(PacketType.COMMAND_RESPONSE, 1, 26, [0, 0, 0, 0]);
  broken[8] ^= 0xff;
  r.push(broken);
  r.push(buildFrame(PacketType.COMMAND_RESPONSE, 2, 26, [0]));
  assert.equal(r.stats.crcErrors, 1);
  assert.equal(frames.length, 1);
  assert.equal(frames[0].seq, 2);
});
