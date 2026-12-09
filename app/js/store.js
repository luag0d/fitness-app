// Local storage in IndexedDB. Nothing ever leaves the device.
//
// Stores:
//   notifications  every BLE notification exactly as received (lossless raw layer)
//   sessions       one record per connection test with its measurements

const DB_NAME = 'whoop';
const DB_VERSION = 1;

/** @returns {Promise<IDBDatabase>} */
export function openDb() {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, DB_VERSION);
    request.onupgradeneeded = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains('notifications')) {
        const store = db.createObjectStore('notifications', { keyPath: 'id', autoIncrement: true });
        store.createIndex('bySession', 'sessionId');
      }
      if (!db.objectStoreNames.contains('sessions')) {
        db.createObjectStore('sessions', { keyPath: 'id' });
      }
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

/** Resolve once a transaction is durably committed. */
function done(tx) {
  return new Promise((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
    tx.onabort = () => reject(tx.error ?? new Error('Transaktion abgebrochen'));
  });
}

/**
 * @typedef {object} NotificationRecord
 * @property {string} sessionId
 * @property {'cmd'|'event'|'data'} char
 * @property {number} receivedAt epoch milliseconds
 * @property {number|null} block running block number during a download
 * @property {ArrayBuffer} bytes notification exactly as received
 */

/**
 * Collects notifications in memory and writes them in batches. `flush()`
 * resolves only after the data is committed, so a block can safely be
 * acknowledged afterwards.
 */
export class NotificationBuffer {
  /** @param {IDBDatabase} db */
  constructor(db) {
    this.db = db;
    /** @type {NotificationRecord[]} */
    this.pending = [];
    this.written = 0;
    this.writtenBytes = 0;
    this.chain = Promise.resolve();
  }

  /** @param {NotificationRecord} record */
  add(record) {
    this.pending.push(record);
  }

  /**
   * Write everything added so far. Calls are serialised. Each run takes what is
   * pending when it starts. A failed batch goes back to the front of the queue,
   * so a later flush only resolves once it is written as well. That keeps
   * "store first, then acknowledge" intact even after a failed periodic flush.
   */
  flush() {
    const run = async () => {
      const batch = this.pending;
      this.pending = [];
      if (batch.length === 0) return;
      try {
        const tx = this.db.transaction('notifications', 'readwrite');
        const store = tx.objectStore('notifications');
        for (const record of batch) store.add(record);
        await done(tx);
      } catch (error) {
        this.pending = batch.concat(this.pending);
        throw error;
      }
      this.written += batch.length;
      for (const record of batch) this.writtenBytes += record.bytes.byteLength;
    };
    this.chain = this.chain.then(run, run);
    return this.chain;
  }
}

/** @param {IDBDatabase} db @param {object} session */
export async function saveSession(db, session) {
  const tx = db.transaction('sessions', 'readwrite');
  tx.objectStore('sessions').put(session);
  await done(tx);
}

/** @param {IDBDatabase} db */
export function listSessions(db) {
  return new Promise((resolve, reject) => {
    const request = db.transaction('sessions').objectStore('sessions').getAll();
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

/** @param {IDBDatabase} db */
export function countNotifications(db) {
  return new Promise((resolve, reject) => {
    const request = db.transaction('notifications').objectStore('notifications').count();
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

/**
 * Read notifications in batches, ordered by id. Each batch uses its own
 * transaction, so the caller may await between batches.
 * @param {IDBDatabase} db
 * @param {(batch: (NotificationRecord & {id: number})[]) => Promise<void>} onBatch
 */
export async function forEachNotificationBatch(db, onBatch, batchSize = 2000) {
  let lastId = 0;
  for (;;) {
    const batch = await new Promise((resolve, reject) => {
      const store = db.transaction('notifications').objectStore('notifications');
      const request = store.getAll(IDBKeyRange.lowerBound(lastId, true), batchSize);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
    if (batch.length === 0) return;
    await onBatch(batch);
    lastId = batch[batch.length - 1].id;
  }
}

/** Ask the browser to keep our data even under storage pressure. */
export async function requestPersistentStorage() {
  if (!navigator.storage?.persist) return { supported: false, persisted: false };
  try {
    const persisted = await navigator.storage.persist();
    return { supported: true, persisted };
  } catch (error) {
    return { supported: true, persisted: false, error: String(error) };
  }
}

export async function storageInfo() {
  const info = { persistSupported: Boolean(navigator.storage?.persist), persisted: null, usage: null, quota: null };
  try {
    if (navigator.storage?.persisted) info.persisted = await navigator.storage.persisted();
    if (navigator.storage?.estimate) {
      const estimate = await navigator.storage.estimate();
      info.usage = estimate.usage ?? null;
      info.quota = estimate.quota ?? null;
    }
  } catch (error) {
    info.error = String(error);
  }
  return info;
}
