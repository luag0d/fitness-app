// Export of all local data as one file (NDJSON, gzip-compressed when the
// browser supports CompressionStream). The file is created first and checked
// by reading it back; sharing happens in a separate tap, because iOS only
// allows the share sheet right after a user gesture.

import { forEachNotificationBatch, listSessions } from './store.js';

export const EXPORT_FORMAT = 'whoop-app-export';
export const EXPORT_VERSION = 1;

/** @param {ArrayBuffer} buffer */
function toBase64(buffer) {
  const bytes = new Uint8Array(buffer);
  let binary = '';
  for (let i = 0; i < bytes.length; i += 0x8000) {
    binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  }
  return btoa(binary);
}

function timestampForFilename(date) {
  const pad = (n) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}-${pad(date.getHours())}${pad(date.getMinutes())}`;
}

/**
 * Build the export file.
 * @param {IDBDatabase} db
 * @param {{appVersion: string, onProgress?: (count: number) => void}} options
 * @returns {Promise<{file: File, sessions: number, notifications: number, compressed: boolean}>}
 */
export async function createExport(db, { appVersion, onProgress }) {
  const compressed = typeof CompressionStream === 'function';
  const encoder = new TextEncoder();
  const parts = [];
  let sink;
  let result;
  if (compressed) {
    const stream = new CompressionStream('gzip');
    sink = stream.writable.getWriter();
    result = new Response(stream.readable).blob();
  } else {
    sink = { write: async (chunk) => parts.push(chunk), close: async () => {} };
    result = null;
  }
  const writeLine = (object) => sink.write(encoder.encode(JSON.stringify(object) + '\n'));

  const now = new Date();
  await writeLine({ kind: 'header', format: EXPORT_FORMAT, version: EXPORT_VERSION, appVersion, createdAt: now.toISOString() });

  const sessions = await listSessions(db);
  for (const session of sessions) await writeLine({ kind: 'session', ...session });

  let notifications = 0;
  await forEachNotificationBatch(db, async (batch) => {
    for (const record of batch) {
      await writeLine({
        kind: 'notification',
        id: record.id,
        sessionId: record.sessionId,
        char: record.char,
        receivedAt: record.receivedAt,
        block: record.block,
        bytes: toBase64(record.bytes),
      });
    }
    notifications += batch.length;
    onProgress?.(notifications);
  });
  await sink.close();

  const blob = compressed ? await result : new Blob(parts);
  const name = `whoop-export-${timestampForFilename(now)}.ndjson${compressed ? '.gz' : ''}`;
  const file = new File([blob], name, { type: compressed ? 'application/gzip' : 'application/x-ndjson' });
  return { file, sessions: sessions.length, notifications, compressed };
}

/**
 * Read an export file back and count its lines per kind.
 * @param {Blob} file
 * @param {boolean} compressed
 */
export async function verifyExport(file, compressed) {
  let stream = file.stream();
  if (compressed) stream = stream.pipeThrough(new DecompressionStream('gzip'));
  const reader = stream.pipeThrough(new TextDecoderStream()).getReader();
  const counts = { header: 0, session: 0, notification: 0, invalid: 0 };
  let rest = '';
  const handle = (line) => {
    if (!line) return;
    try {
      const kind = JSON.parse(line).kind;
      if (kind in counts) counts[kind]++;
      else counts.invalid++;
    } catch {
      counts.invalid++;
    }
  };
  for (;;) {
    const { value, done } = await reader.read();
    if (done) break;
    const lines = (rest + value).split('\n');
    rest = lines.pop();
    lines.forEach(handle);
  }
  handle(rest);
  return counts;
}

/**
 * Hand the file to the iOS share sheet, or fall back to a download link.
 * Must be called directly from a click handler.
 * @param {File} file
 * @returns {Promise<'geteilt'|'abgebrochen'|'heruntergeladen'>}
 */
export async function shareFile(file) {
  if (navigator.canShare?.({ files: [file] })) {
    try {
      await navigator.share({ files: [file], title: file.name });
      return 'geteilt';
    } catch (error) {
      if (error?.name === 'AbortError') return 'abgebrochen';
      throw error;
    }
  }
  const url = URL.createObjectURL(file);
  const link = document.createElement('a');
  link.href = url;
  link.download = file.name;
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 60_000);
  return 'heruntergeladen';
}
