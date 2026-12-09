import { test } from 'node:test';
import assert from 'node:assert/strict';
import { NotificationBuffer } from '../app/js/store.js';

/**
 * Minimal stand-in for IDBDatabase: each transaction completes or fails
 * asynchronously. The first `failures` transactions fail.
 */
function fakeDb(failures = 0) {
  const stored = [];
  let remaining = failures;
  return {
    stored,
    transaction() {
      const added = [];
      const tx = { objectStore: () => ({ add: (record) => added.push(record) }) };
      setTimeout(() => {
        if (remaining > 0) {
          remaining--;
          tx.error = new Error('QuotaExceededError');
          tx.onerror?.();
        } else {
          stored.push(...added);
          tx.oncomplete?.();
        }
      }, 0);
      return tx;
    },
  };
}

const record = (name) => ({ sessionId: 's', char: 'data', receivedAt: 0, block: 1, bytes: new ArrayBuffer(4), name });
const names = (records) => records.map((r) => r.name);

test('ein fehlgeschlagener Flush behält seine Pakete für den nächsten', async () => {
  const db = fakeDb(1);
  const buffer = new NotificationBuffer(db);
  buffer.add(record('a'));
  await assert.rejects(buffer.flush());
  buffer.add(record('b'));
  await buffer.flush();
  assert.deepEqual(names(db.stored), ['a', 'b']);
  assert.equal(buffer.written, 2);
  assert.equal(buffer.writtenBytes, 8);
});

test('ein Flush hinter einem fehlgeschlagenen löst erst auf, wenn alles geschrieben ist', async () => {
  // Periodischer Flush und Flush am Blockende laufen direkt hintereinander, der erste scheitert.
  const db = fakeDb(1);
  const buffer = new NotificationBuffer(db);
  buffer.add(record('a'));
  const periodic = buffer.flush();
  buffer.add(record('b'));
  const beforeAck = buffer.flush();
  await assert.rejects(periodic);
  await beforeAck;
  assert.deepEqual(names(db.stored), ['a', 'b']);
});

test('scheitert auch der Flush vor der Quittung, lehnt er ab', async () => {
  const db = fakeDb(2);
  const buffer = new NotificationBuffer(db);
  buffer.add(record('a'));
  const periodic = buffer.flush();
  const beforeAck = buffer.flush();
  await assert.rejects(periodic);
  await assert.rejects(beforeAck);
  assert.deepEqual(db.stored, []);
  assert.equal(buffer.pending.length, 1);
});

test('ohne Fehler wird jedes Paket genau einmal geschrieben', async () => {
  const db = fakeDb(0);
  const buffer = new NotificationBuffer(db);
  buffer.add(record('a'));
  const first = buffer.flush();
  buffer.add(record('b'));
  await Promise.all([first, buffer.flush()]);
  await buffer.flush();
  assert.deepEqual(names(db.stored), ['a', 'b']);
  assert.equal(buffer.written, 2);
});
