// Connection test: bonding, one-time handshake, probe and full download.
// See docs/protokoll.md for the protocol and docs/phase-1-verbindungstest.md
// for the test procedure.

import { PacketType, toHex } from './protocol/frame.js';
import { Reassembler } from './protocol/reassembler.js';
import {
  Command, CommandName, buildCommand, setClockPayload, historyAckPayload,
} from './protocol/commands.js';
import {
  MetaType, metaType, parseHistoryEnd, parseHistoricalHeader, parseBatteryResponse,
  clockPlausibility,
} from './protocol/metadata.js';
import { NOTIFY_CHARACTERISTICS } from './ble.js';
import { NotificationBuffer, saveSession } from './store.js';

const RESPONSE_TIMEOUT_MS = 2500;
const SETTLE_BEFORE_DOWNLOAD_MS = 1500;
const IDLE_TIMEOUT_MS = { probe: 15_000, full: 60_000 };
const PERIODIC_FLUSH_MS = 2000;
const MAX_LOG_LINES = 500;

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const nowUnix = () => Math.floor(Date.now() / 1000);

export class TestSession extends EventTarget {
  /**
   * @param {{connection: import('./ble.js').WhoopConnection, db: IDBDatabase, appVersion: string}} deps
   */
  constructor({ connection, db, appVersion }) {
    super();
    this.connection = connection;
    this.db = db;
    this.appVersion = appVersion;
    this.seq = 0;
    this.handshakeDone = false;
    this.download = null;
    this.pendingResponses = new Map();
    this.reassemblers = new Map();
    this.buffer = null;
    this.flushTimer = null;
    this.logLines = [];
    this.connectionInfo = {};
    this.downloads = [];
    this.probeSucceeded = false;

    connection.addEventListener('disconnected', () => this.#handleDisconnect());
  }

  // ---------------------------------------------------------------- public

  /** Step 1. Must start from a click handler because of requestDevice(). */
  async connect() {
    const startedAt = Date.now();
    this.id = new Date(startedAt).toISOString();
    this.connectionInfo = { startedAt };
    this.log('Gerät auswählen …');
    const device = await this.connection.requestDevice();
    this.connectionInfo.deviceName = device.name ?? '(ohne Namen)';
    this.log(`Gerät gewählt: ${this.connectionInfo.deviceName}`);

    const connectStart = Date.now();
    await this.connection.connect();
    this.connectionInfo.gattConnectMs = Date.now() - connectStart;
    this.log(`GATT verbunden nach ${this.connectionInfo.gattConnectMs} ms`);

    this.buffer = new NotificationBuffer(this.db);
    clearInterval(this.flushTimer);
    this.flushTimer = setInterval(() => this.#flushQuietly(), PERIODIC_FLUSH_MS);
    this.handshakeDone = false;
    this.downloads = [];

    const failed = await this.#subscribeAll(NOTIFY_CHARACTERISTICS.map((c) => c.name));
    await this.#bond();
    if (failed.length) {
      this.log(`Abo nach dem Koppeln wiederholen: ${failed.join(', ')}`);
      const stillFailed = await this.#subscribeAll(failed);
      if (stillFailed.length) throw new Error(`Benachrichtigungen fehlen: ${stillFailed.join(', ')}`);
    }
    await this.#handshake();
    this.connectionInfo.totalConnectMs = Date.now() - startedAt;
    this.log(`Bereit nach ${this.connectionInfo.totalConnectMs} ms`);
    await this.persist();
    this.#changed();
  }

  /**
   * Step 2/4. Probe never acknowledges; full stores every block before acknowledging it.
   * @param {'probe'|'full'} mode
   */
  async startDownload(mode) {
    if (!this.handshakeDone) throw new Error('Erst verbinden');
    if (this.download) throw new Error('Download läuft bereits');
    const download = {
      mode,
      startedAt: Date.now(),
      endedAt: null,
      endReason: null,
      block: 1,
      blocksCompleted: 0,
      acksSent: 0,
      framesByType: {},
      notifications: 0,
      bytes: 0,
      historicalRecords: 0,
      firstRecordUnix: null,
      lastRecordUnix: null,
      firstDataAt: null,
      historyEnds: [],
      // Per-block timings in ms relative to t0, to find where the time goes.
      t0: performance.now(),
      currentBlock: null,
      blockTimings: [],
      wakeLock: null,
      ackChain: Promise.resolve(),
    };
    this.download = download;
    download.wakeLockStatus = await this.#acquireWakeLock(download);
    this.log(`${mode === 'probe' ? 'Probe' : 'Voll'}-Download startet (Wake Lock: ${download.wakeLockStatus})`);
    this.#armIdleWatchdog();
    await this.#send(Command.SEND_HISTORICAL_DATA, [0x00], { withResponse: true });
    this.#changed();
  }

  /** Stop a running download without acknowledging anything further. */
  async abortDownload() {
    if (!this.download) return;
    this.log('Abbruch angefordert');
    await this.#finishDownload('abgebrochen', { sendAbort: true });
  }

  disconnect() {
    this.connection.disconnect();
  }

  /** Measurements of this session as a plain object (for the report and the export). */
  report() {
    return {
      id: this.id,
      appVersion: this.appVersion,
      connection: this.connectionInfo,
      downloads: this.downloads,
      current: this.download ? summarize(this.download, Date.now()) : null,
      buffer: this.buffer ? { written: this.buffer.written, writtenBytes: this.buffer.writtenBytes } : null,
      reassembler: Object.fromEntries([...this.reassemblers].map(([name, r]) => [name, { ...r.stats }])),
    };
  }

  async persist() {
    if (!this.id) return;
    await saveSession(this.db, { ...this.report(), log: this.logLines.slice(-MAX_LOG_LINES) });
  }

  log(message) {
    const line = `${new Date().toLocaleTimeString('de-DE')}  ${message}`;
    this.logLines.push(line);
    if (this.logLines.length > MAX_LOG_LINES * 2) this.logLines = this.logLines.slice(-MAX_LOG_LINES);
    this.dispatchEvent(new CustomEvent('log', { detail: line }));
  }

  // ------------------------------------------------------- connection steps

  async #subscribeAll(names) {
    const failed = [];
    for (const name of names) {
      if (!this.reassemblers.has(name)) {
        this.reassemblers.set(name, new Reassembler((frame) => this.#onFrame(name, frame)));
      }
      try {
        await this.connection.subscribe(name, (bytes, receivedAt) => this.#onNotification(name, bytes, receivedAt));
        this.log(`Benachrichtigungen aktiv: ${name}`);
      } catch (error) {
        this.log(`Abo ${name} fehlgeschlagen: ${error.message}`);
        failed.push(name);
      }
    }
    return failed;
  }

  /** One confirmed write of GET_BATTERY_LEVEL triggers just-works bonding. */
  async #bond() {
    this.log('Koppeln: bestätigter Schreibzugriff GET_BATTERY_LEVEL');
    const started = Date.now();
    const response = this.#expectResponse(Command.GET_BATTERY_LEVEL);
    await this.#send(Command.GET_BATTERY_LEVEL, [0x00], { withResponse: true });
    this.connectionInfo.bondWriteMs = Date.now() - started;
    this.connectionInfo.bonded = true;
    this.log(`Schreibzugriff bestätigt nach ${this.connectionInfo.bondWriteMs} ms`);
    const frame = await response;
    // The first reading after connecting is stale, it only counts as a sign of life.
    this.connectionInfo.firstBatteryResponse = frame ? toHex(frame.payload) : null;
    this.log(frame ? 'Erste Antwort auf Kanal cmd erhalten' : 'Keine Antwort auf GET_BATTERY_LEVEL');
  }

  /** Runs exactly once per connection; repeating it breaks the download. */
  async #handshake() {
    if (this.handshakeDone) return;
    this.handshakeDone = true;
    const responses = {};
    const ask = async (cmd, payload = [0x00]) => {
      const pending = this.#expectResponse(cmd);
      await this.#send(cmd, payload);
      const frame = await pending;
      responses[CommandName[cmd]] = frame ? toHex(frame.payload) : null;
      return frame;
    };
    await ask(Command.GET_HELLO_HARVARD);
    await ask(Command.GET_ADVERTISING_NAME_HARVARD);
    await ask(Command.SET_CLOCK, setClockPayload(nowUnix()));
    await ask(Command.SEND_R10_R11_REALTIME, [0x00]);
    await ask(Command.GET_DATA_RANGE);
    const battery = await ask(Command.GET_BATTERY_LEVEL);
    this.connectionInfo.batteryPercent = battery ? parseBatteryResponse(battery) : null;
    try {
      this.connectionInfo.standardBatteryPercent = await this.connection.readStandardBattery();
    } catch (error) {
      this.connectionInfo.standardBatteryPercent = null;
      this.log(`Standard-Akku nicht lesbar: ${error.message}`);
    }
    this.connectionInfo.responses = responses;
    const answered = Object.values(responses).filter(Boolean).length;
    this.log(`Handshake fertig, ${answered} von ${Object.keys(responses).length} Antworten`);
    this.log(`Akku: ${this.connectionInfo.batteryPercent ?? '–'} % (Protokoll), ${this.connectionInfo.standardBatteryPercent ?? '–'} % (Standard)`);
    await sleep(SETTLE_BEFORE_DOWNLOAD_MS);
  }

  // ------------------------------------------------------- incoming data

  #onNotification(name, bytes, receivedAt) {
    // Store first, then parse: a HISTORY_END is thus always in the buffer before it is handled.
    const download = this.download;
    this.buffer?.add({
      sessionId: this.id,
      char: name,
      receivedAt,
      block: download ? download.block : null,
      bytes: bytes.buffer,
    });
    if (download) {
      download.notifications++;
      download.bytes += bytes.byteLength;
      if (download.currentBlock) download.currentBlock.bytes += bytes.byteLength;
    }
    this.reassemblers.get(name)?.push(bytes);
  }

  #onFrame(name, frame) {
    if (frame.type === PacketType.COMMAND_RESPONSE) {
      const resolve = this.pendingResponses.get(frame.cmd);
      if (resolve) {
        this.pendingResponses.delete(frame.cmd);
        resolve(frame);
      }
    }
    const download = this.download;
    if (!download) return;
    download.framesByType[frame.type] = (download.framesByType[frame.type] ?? 0) + 1;
    if (name !== 'data') return;
    download.firstDataAt ??= Date.now();
    this.#armIdleWatchdog();

    const header = parseHistoricalHeader(frame);
    if (header) {
      download.historicalRecords++;
      if (download.currentBlock) download.currentBlock.records++;
      download.firstRecordUnix ??= header.unix;
      download.lastRecordUnix = header.unix;
      download.recordVersion ??= header.version;
      if (download.historicalRecords === 1) {
        this.log(`Erster Datensatz: ${formatUnix(header.unix)}, Puls ${header.heartRate}, Version ${header.version}`);
      }
      return;
    }

    switch (metaType(frame)) {
      case MetaType.HISTORY_START:
        download.currentBlock = {
          block: download.block, startAt: elapsed(download), endAt: null, records: 0, bytes: 0,
        };
        this.log(`Block ${download.block}: Start`);
        break;
      case MetaType.HISTORY_END: {
        const timing = download.currentBlock ?? {
          block: download.block, startAt: null, endAt: null, records: 0, bytes: 0,
        };
        timing.endAt = elapsed(download);
        download.currentBlock = null;
        download.ackChain = download.ackChain.then(() => this.#onHistoryEnd(download, frame, timing));
        break;
      }
      case MetaType.HISTORY_COMPLETE:
        download.ackChain = download.ackChain.then(() => this.#finishDownload('fertig'));
        break;
      default:
        break;
    }
  }

  async #onHistoryEnd(download, frame, timing) {
    if (this.download !== download) return;
    download.blockTimings.push(timing);
    let end;
    try {
      end = parseHistoryEnd(frame);
    } catch (error) {
      this.log(`Blockende nicht lesbar: ${error.message}`);
      await this.#finishDownload('fehler', { sendAbort: true });
      return;
    }
    download.blocksCompleted++;
    download.historyEnds.push({ unix: end.unix, trim: end.trim });
    this.log(`Block ${download.block}: Ende (${formatUnix(end.unix)}, Trim ${end.trim}), ${download.historicalRecords} Datensätze bisher`);

    if (download.mode === 'probe') {
      timing.doneAt = timing.endAt;
      this.probeSucceeded = true;
      await this.#finishDownload('probe-fertig', { sendAbort: true });
      return;
    }

    // Full mode: commit everything received so far, only then let the strap free the block.
    const flushStart = elapsed(download);
    try {
      await this.buffer.flush();
    } catch (error) {
      this.log(`Speichern fehlgeschlagen, keine Quittung: ${error.message}`);
      await this.#finishDownload('speicherfehler', { sendAbort: true });
      return;
    }
    if (this.download !== download) return;
    const ackStart = elapsed(download);
    timing.flushMs = ackStart - flushStart;
    await this.#send(Command.HISTORICAL_DATA_RESULT, historyAckPayload(end.ackData), { withResponse: true });
    timing.doneAt = elapsed(download);
    timing.ackMs = timing.doneAt - ackStart;
    download.acksSent++;
    download.block++;
    this.#changed();
  }

  // ------------------------------------------------------- helpers

  async #send(cmd, payload, { withResponse = false } = {}) {
    this.seq = (this.seq + 1) & 0xff;
    await this.connection.write(buildCommand(cmd, this.seq, payload), { withResponse });
  }

  /** Resolves with the response frame, or null after a timeout. */
  #expectResponse(cmd) {
    return new Promise((resolve) => {
      const timer = setTimeout(() => {
        if (this.pendingResponses.get(cmd) === finish) this.pendingResponses.delete(cmd);
        resolve(null);
      }, RESPONSE_TIMEOUT_MS);
      const finish = (frame) => {
        clearTimeout(timer);
        resolve(frame);
      };
      this.pendingResponses.set(cmd, finish);
    });
  }

  #armIdleWatchdog() {
    const download = this.download;
    if (!download) return;
    clearTimeout(download.idleTimer);
    download.idleTimer = setTimeout(() => {
      if (this.download !== download) return;
      this.log(`Seit ${IDLE_TIMEOUT_MS[download.mode] / 1000} s keine Daten`);
      this.#finishDownload('leerlauf', { sendAbort: true });
    }, IDLE_TIMEOUT_MS[download.mode]);
  }

  async #finishDownload(reason, { sendAbort = false } = {}) {
    const download = this.download;
    if (!download) return;
    this.download = null;
    clearTimeout(download.idleTimer);
    download.endedAt = Date.now();
    download.endReason = reason;
    if (sendAbort && this.connection.connected) {
      try {
        await this.#send(Command.ABORT_HISTORICAL_TRANSMITS, [0x00]);
      } catch (error) {
        this.log(`Abbruch-Befehl fehlgeschlagen: ${error.message}`);
      }
    }
    try {
      await download.wakeLock?.release();
    } catch {
      // released already
    }
    await this.#flushQuietly();
    if (download.mode === 'probe' && download.historicalRecords > 0) this.probeSucceeded = true;
    const summary = summarize(download, download.endedAt);
    this.downloads.push(summary);
    this.log(`Download beendet: ${reason}, ${summary.blocksCompleted} Blöcke, ${summary.historicalRecords} Datensätze, ${formatBytes(summary.bytes)} in ${(summary.durationMs / 1000).toFixed(1)} s`);
    if (summary.clock && summary.clock !== 'ok') {
      this.log(`WARNUNG: Zeitstempel unplausibel (${summary.clock}). Das Armband hat womöglich die Uhrzeit verloren.`);
    }
    await this.persist();
    this.#changed();
  }

  async #acquireWakeLock(download) {
    if (!navigator.wakeLock?.request) return 'nicht verfügbar';
    try {
      download.wakeLock = await navigator.wakeLock.request('screen');
      return 'aktiv';
    } catch (error) {
      return `abgelehnt (${error.name})`;
    }
  }

  async #flushQuietly() {
    if (!this.buffer) return;
    try {
      await this.buffer.flush();
    } catch (error) {
      this.log(`Speichern fehlgeschlagen: ${error.message}`);
    }
  }

  async #handleDisconnect() {
    this.log('Verbindung getrennt');
    this.handshakeDone = false;
    for (const resolve of this.pendingResponses.values()) resolve(null);
    this.pendingResponses.clear();
    for (const reassembler of this.reassemblers.values()) reassembler.reset();
    if (this.download) await this.#finishDownload('verbindung-getrennt');
    clearInterval(this.flushTimer);
    await this.#flushQuietly();
    await this.persist();
    this.#changed();
  }

  #changed() {
    this.dispatchEvent(new Event('change'));
  }
}

/** Derived measurements of one download. */
export function summarize(download, at) {
  const durationMs = (download.endedAt ?? at) - download.startedAt;
  const spanSeconds = download.firstRecordUnix !== null && download.lastRecordUnix !== null
    ? download.lastRecordUnix - download.firstRecordUnix
    : null;
  const seconds = durationMs / 1000;
  const timing = summarizeBlockTimings(download.blockTimings ?? []);
  const projection = projectDay(timing, download.historicalRecords, spanSeconds);
  const newest = download.lastRecordUnix ?? download.historyEnds.at(-1)?.unix ?? null;
  return {
    mode: download.mode,
    startedAt: new Date(download.startedAt).toISOString(),
    endReason: download.endReason,
    durationMs,
    timeToFirstDataMs: download.firstDataAt ? download.firstDataAt - download.startedAt : null,
    blocksCompleted: download.blocksCompleted,
    acksSent: download.acksSent,
    notifications: download.notifications,
    bytes: download.bytes,
    bytesPerSecond: seconds > 0 ? Math.round(download.bytes / seconds) : null,
    framesByType: { ...download.framesByType },
    historicalRecords: download.historicalRecords,
    recordVersion: download.recordVersion ?? null,
    firstRecord: download.firstRecordUnix ? new Date(download.firstRecordUnix * 1000).toISOString() : null,
    lastRecord: download.lastRecordUnix ? new Date(download.lastRecordUnix * 1000).toISOString() : null,
    recordedSpanSeconds: spanSeconds,
    historyEnds: download.historyEnds.slice(-20),
    clock: newest !== null ? clockPlausibility(newest, Math.floor(at / 1000)) : null,
    projection,
    timing,
    wakeLock: download.wakeLockStatus,
  };
}

const sum = (values) => values.reduce((total, value) => total + value, 0);
const round = (value) => Math.round(value);

/**
 * Where the time of a download goes, per phase:
 * transfer (HISTORY_START → HISTORY_END), flush (IndexedDB commit),
 * ack (confirmed write) and gap (ack done → next HISTORY_START).
 * Blocks containing records are summed separately as the basis for the projection.
 * @param {Array<{block: number, startAt: number|null, endAt: number|null, doneAt?: number,
 *   flushMs?: number, ackMs?: number, records: number, bytes: number}>} timings
 */
export function summarizeBlockTimings(timings) {
  if (timings.length === 0) return null;
  const transfer = [];
  const gaps = [];
  let dataMs = 0;
  let dataRecords = 0;
  let dataBytes = 0;
  timings.forEach((t, i) => {
    if (t.startAt !== null && t.endAt !== null) transfer.push(t.endAt - t.startAt);
    const next = timings[i + 1];
    if (next?.startAt != null && t.doneAt != null) gaps.push(next.startAt - t.doneAt);
    if (t.records > 0 && t.startAt !== null) {
      // A block's cycle runs until the next block starts, so gaps are included.
      const cycleEnd = next?.startAt ?? t.doneAt ?? t.endAt;
      if (cycleEnd != null) {
        dataMs += cycleEnd - t.startAt;
        dataRecords += t.records;
        dataBytes += t.bytes;
      }
    }
  });
  const flush = timings.map((t) => t.flushMs).filter((v) => v != null);
  const ack = timings.map((t) => t.ackMs).filter((v) => v != null);
  return {
    blocks: timings.length,
    transferMs: round(sum(transfer)),
    flushMs: round(sum(flush)),
    ackMs: round(sum(ack)),
    gapMs: round(sum(gaps)),
    avgTransferMs: transfer.length ? round(sum(transfer) / transfer.length) : null,
    avgFlushMs: flush.length ? round(sum(flush) / flush.length) : null,
    avgAckMs: ack.length ? round(sum(ack) / ack.length) : null,
    avgGapMs: gaps.length ? round(sum(gaps) / gaps.length) : null,
    dataBlocks: { ms: round(dataMs), records: dataRecords, bytes: dataBytes },
    // The last blocks raw, rounded, for closer analysis.
    recent: timings.slice(-30).map((t) => ({
      block: t.block,
      transferMs: t.startAt !== null && t.endAt !== null ? round(t.endAt - t.startAt) : null,
      flushMs: t.flushMs != null ? round(t.flushMs) : null,
      ackMs: t.ackMs != null ? round(t.ackMs) : null,
      records: t.records,
      bytes: t.bytes,
    })),
  };
}

/**
 * Project the sync of one recorded day from the record rate of data blocks.
 * Blocks with only firmware logs are left out, they would distort the rate.
 * @param {ReturnType<typeof summarizeBlockTimings>} timing
 * @param {number} records all historical records of the download
 * @param {number|null} spanSeconds recorded time covered by those records
 */
export function projectDay(timing, records, spanSeconds) {
  const data = timing?.dataBlocks;
  if (!data || data.records === 0 || data.ms <= 0) return null;
  const recordsPerSecond = data.records / (data.ms / 1000);
  const bytesPerRecord = data.bytes / data.records;
  // Records per recorded second; ~1 at 1 Hz. Measured only over a meaningful span.
  const recordsPerRecordedSecond = spanSeconds && spanSeconds >= 60 ? records / (spanSeconds + 1) : 1;
  const recordsPerDay = 86_400 * recordsPerRecordedSecond;
  return {
    recordsPerSecond: Math.round(recordsPerSecond * 10) / 10,
    bytesPerRecord: Math.round(bytesPerRecord),
    recordsPerRecordedSecond: Math.round(recordsPerRecordedSecond * 100) / 100,
    syncSecondsPerDay: Math.round(recordsPerDay / recordsPerSecond),
    bytesPerDay: Math.round(recordsPerDay * bytesPerRecord),
  };
}

function elapsed(download) {
  return performance.now() - download.t0;
}

function formatUnix(unix) {
  return new Date(unix * 1000).toLocaleString('de-DE');
}

export function formatBytes(bytes) {
  if (bytes == null) return '–';
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 ** 2) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / 1024 ** 2).toFixed(1)} MB`;
}
