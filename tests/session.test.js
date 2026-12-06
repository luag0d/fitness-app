import { test } from 'node:test';
import assert from 'node:assert/strict';
import { summarize, formatBytes } from '../app/js/session.js';

const base = {
  mode: 'probe',
  startedAt: 1_000_000,
  endedAt: 1_060_000, // 60 s
  endReason: 'probe-fertig',
  blocksCompleted: 1,
  acksSent: 0,
  framesByType: { 47: 600 },
  notifications: 5000,
  bytes: 1_200_000,
  historicalRecords: 600,
  firstRecordUnix: 1_765_000_000,
  lastRecordUnix: 1_765_000_600, // 10 Minuten aufgezeichnet
  firstDataAt: 1_002_000,
  historyEnds: [{ unix: 1_765_000_600, trim: 1 }],
  wakeLockStatus: 'aktiv',
};

test('summarize rechnet Durchsatz und Hochrechnung pro Tag', () => {
  const s = summarize(base, base.endedAt);
  assert.equal(s.durationMs, 60_000);
  assert.equal(s.timeToFirstDataMs, 2000);
  assert.equal(s.bytesPerSecond, 20_000);
  assert.equal(s.recordedSpanSeconds, 600);
  // 60 s für 600 s Daten → ein Tag dauert 8640 s
  assert.equal(s.projection.syncSecondsPerDay, 8640);
  assert.equal(s.projection.bytesPerDay, 172_800_000);
});

test('summarize meldet unplausible Uhrzeit des Armbands', () => {
  const s = summarize({ ...base, firstRecordUnix: 100, lastRecordUnix: 200 }, base.endedAt);
  assert.equal(s.clock, 'zu-alt');
});

test('summarize kommt ohne Datensätze aus', () => {
  const s = summarize({
    ...base, historicalRecords: 0, firstRecordUnix: null, lastRecordUnix: null, historyEnds: [],
  }, base.endedAt);
  assert.equal(s.projection, null);
  assert.equal(s.clock, null);
});

test('formatBytes', () => {
  assert.equal(formatBytes(512), '512 B');
  assert.equal(formatBytes(2048), '2.0 KB');
  assert.equal(formatBytes(3 * 1024 * 1024), '3.0 MB');
});
