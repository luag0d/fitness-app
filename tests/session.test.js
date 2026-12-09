import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  summarize, summarizeBlockTimings, projectDay, formatBytes,
} from '../app/js/session.js';

// Ein Block nur mit Firmware-Logs, danach zwei Datenblöcke mit je 50 Datensätzen.
const timings = [
  { block: 1, startAt: 0, endAt: 400, flushMs: 20, ackMs: 80, doneAt: 500, records: 0, bytes: 4000 },
  { block: 2, startAt: 550, endAt: 1150, flushMs: 30, ackMs: 70, doneAt: 1250, records: 50, bytes: 5700 },
  { block: 3, startAt: 1300, endAt: 1900, flushMs: 30, ackMs: 70, doneAt: 2050, records: 50, bytes: 5700 },
];

const base = {
  mode: 'full',
  startedAt: 1_000_000,
  endedAt: 1_002_100,
  endReason: 'fertig',
  blocksCompleted: 3,
  acksSent: 3,
  framesByType: { 47: 100, 50: 40 },
  notifications: 200,
  bytes: 15_400,
  historicalRecords: 100,
  firstRecordUnix: 1_765_000_000,
  lastRecordUnix: 1_765_000_099,
  firstDataAt: 1_000_100,
  historyEnds: [{ unix: 1_765_000_100, trim: 3 }],
  blockTimings: timings,
  wakeLockStatus: 'aktiv',
};

test('summarizeBlockTimings teilt die Zeit auf Übertragung, Speichern, Quittung und Lücken auf', () => {
  const t = summarizeBlockTimings(timings);
  assert.equal(t.blocks, 3);
  assert.equal(t.transferMs, 400 + 600 + 600);
  assert.equal(t.flushMs, 80);
  assert.equal(t.ackMs, 220);
  assert.equal(t.gapMs, 50 + 50);
  assert.equal(t.avgAckMs, 73);
  // Datenblöcke: Block 2 bis Start von Block 3 (750 ms), Block 3 bis Quittung (750 ms)
  assert.deepEqual(t.dataBlocks, { ms: 1500, records: 100, bytes: 11_400 });
  assert.equal(t.recent.length, 3);
});

test('summarizeBlockTimings kommt ohne Blöcke aus', () => {
  assert.equal(summarizeBlockTimings([]), null);
});

test('projectDay rechnet aus der Datensatzrate und lässt reine Log-Blöcke weg', () => {
  const p = projectDay(summarizeBlockTimings(timings), 100, 99);
  // 100 Datensätze in 1,5 s = 66,7/s; bei 1 Hz also 86400 / 66,7 = 1296 s pro Tag
  assert.equal(p.recordsPerSecond, 66.7);
  assert.equal(p.bytesPerRecord, 114);
  assert.equal(p.recordsPerRecordedSecond, 1);
  assert.equal(p.syncSecondsPerDay, 1296);
  assert.equal(p.bytesPerDay, 9_849_600);
});

test('projectDay ohne Datensätze liefert null', () => {
  const onlyLogs = summarizeBlockTimings([timings[0]]);
  assert.equal(projectDay(onlyLogs, 0, null), null);
});

test('summarize enthält Durchsatz, Zeitanteile und Hochrechnung', () => {
  const s = summarize(base, base.endedAt);
  assert.equal(s.durationMs, 2100);
  assert.equal(s.timeToFirstDataMs, 100);
  assert.equal(s.bytesPerSecond, 7333);
  assert.equal(s.recordedSpanSeconds, 99);
  assert.equal(s.timing.blocks, 3);
  assert.equal(s.projection.syncSecondsPerDay, 1296);
});

test('summarize meldet unplausible Uhrzeit des Armbands', () => {
  const s = summarize({ ...base, firstRecordUnix: 100, lastRecordUnix: 200 }, base.endedAt);
  assert.equal(s.clock, 'zu-alt');
});

test('summarize kommt ohne Datensätze und ohne Zeiten aus', () => {
  const s = summarize({
    ...base, historicalRecords: 0, firstRecordUnix: null, lastRecordUnix: null, historyEnds: [], blockTimings: [],
  }, base.endedAt);
  assert.equal(s.projection, null);
  assert.equal(s.timing, null);
  assert.equal(s.clock, null);
});

test('formatBytes', () => {
  assert.equal(formatBytes(512), '512 B');
  assert.equal(formatBytes(2048), '2.0 KB');
  assert.equal(formatBytes(3 * 1024 * 1024), '3.0 MB');
});
