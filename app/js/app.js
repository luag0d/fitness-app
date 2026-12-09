import { WhoopConnection, isBluetoothAvailable } from './ble.js';
import { TestSession, formatBytes } from './session.js';
import {
  openDb, countNotifications, requestPersistentStorage, storageInfo,
} from './store.js';
import { createExport, verifyExport, shareFile } from './export.js';

export const APP_VERSION = '0.2.0';

const $ = (id) => document.getElementById(id);

const state = {
  db: null,
  session: null,
  connected: false,
  busy: false,
  exportFile: null,
  exportCreated: false,
};

function setText(id, text, bad = false) {
  const element = $(id);
  element.textContent = text;
  element.classList.toggle('bad', bad);
}

function appendLog(line) {
  const log = $('log');
  log.textContent += `${line}\n`;
  log.scrollTop = log.scrollHeight;
}

function formatDuration(ms) {
  if (ms == null) return '–';
  const seconds = Math.round(ms / 1000);
  if (seconds < 120) return `${seconds} s`;
  const minutes = Math.floor(seconds / 60);
  return minutes < 120 ? `${minutes} min ${seconds % 60} s` : `${(minutes / 60).toFixed(1)} h`;
}

function formatDate(iso) {
  return iso ? new Date(iso).toLocaleString('de-DE') : '–';
}

/** Share of transfer, storing, acknowledging and gaps in the total download time. */
function formatTiming(timing, durationMs) {
  if (!timing || !durationMs) return '–';
  const share = (ms) => `${Math.round((ms / durationMs) * 100)} %`;
  return [
    `Übertragung ${share(timing.transferMs)}`,
    `Speichern ${share(timing.flushMs)}`,
    `Quittung ${share(timing.ackMs)} (Ø ${timing.avgAckMs ?? '–'} ms)`,
    `Lücken ${share(timing.gapMs)}`,
  ].join(' · ');
}

const CLOCK_TEXT = {
  ok: 'plausibel',
  'zu-alt': 'veraltet: Uhrzeit vermutlich verloren',
  'in-zukunft': 'in der Zukunft',
};

function render() {
  const session = state.session;
  const report = session?.report();
  const download = report?.current ?? report?.downloads.at(-1) ?? null;
  const running = Boolean(report?.current);

  $('btn-connect').disabled = !isBluetoothAvailable() || state.connected || state.busy;
  $('btn-disconnect').disabled = !state.connected;
  $('btn-probe').disabled = !state.connected || running || state.busy;
  const fullAllowed = Boolean(session?.probeSucceeded) && state.exportCreated && $('chk-full').checked;
  $('btn-full').disabled = !state.connected || running || state.busy || !fullAllowed;
  $('btn-abort').disabled = !running;
  $('btn-share').disabled = !state.exportFile;
  $('f-full-gate').textContent = [
    session?.probeSucceeded ? 'Probe erfolgreich' : 'Probe fehlt',
    state.exportCreated ? 'Export erstellt' : 'Export fehlt',
    $('chk-full').checked ? 'Export bestätigt' : 'Bestätigung fehlt',
  ].join(' · ');

  if (report) {
    const c = report.connection;
    setText('f-device', c.deviceName ?? '–');
    // The standard battery channel (0x2A19) reported 10 % at 99.7 % real charge in the
    // Phase 1 test, so only the protocol value counts; the other is shown for comparison.
    setText('f-battery', c.batteryPercent != null
      ? `${c.batteryPercent} %${c.standardBatteryPercent != null ? ` (Standard-Kanal: ${c.standardBatteryPercent} %, unzuverlässig)` : ''}`
      : '–');
    setText('f-connect-time', c.totalConnectMs != null
      ? `${formatDuration(c.totalConnectMs)} gesamt, GATT ${c.gattConnectMs} ms`
      : '–');
    if (c.responses) {
      const entries = Object.entries(c.responses);
      const answered = entries.filter(([, v]) => v).length;
      setText('f-handshake', `${answered} von ${entries.length} Antworten`, answered === 0);
    }
  }

  if (download) {
    setText('f-mode', `${download.mode === 'probe' ? 'Probe' : 'Voll'}${running ? ', läuft' : `, ${download.endReason}`}`);
    setText('f-duration', formatDuration(download.durationMs));
    setText('f-blocks', `${download.blocksCompleted} fertig, ${download.acksSent} quittiert`);
    setText('f-records', String(download.historicalRecords));
    setText('f-span', download.firstRecord ? `${formatDate(download.firstRecord)} – ${formatDate(download.lastRecord)}` : '–');
    setText('f-bytes', `${formatBytes(download.bytes)} · ${formatBytes(download.bytesPerSecond)}/s`);
    const p = download.projection;
    setText('f-projection', p
      ? `1 Tag ≈ ${formatDuration(p.syncSecondsPerDay * 1000)} Sync, ${formatBytes(p.bytesPerDay)} (${p.recordsPerSecond} Datensätze/s)`
      : '–');
    setText('f-timing', formatTiming(download.timing, download.durationMs));
    setText('f-clock', download.clock ? CLOCK_TEXT[download.clock] : '–', download.clock && download.clock !== 'ok');
    setText('f-wakelock', download.wakeLock ?? '–');
  }
}

async function refreshStorage() {
  const info = await storageInfo();
  setText('f-persisted', info.persisted == null ? (info.persistSupported ? 'unbekannt' : 'nicht unterstützt') : info.persisted ? 'ja' : 'nein', info.persisted === false);
  setText('f-usage', info.usage != null ? `${formatBytes(info.usage)} von ${formatBytes(info.quota)}` : '–');
  if (state.db) setText('f-notifications', String(await countNotifications(state.db)));
  return info;
}

function environment() {
  return {
    userAgent: navigator.userAgent,
    webBluetooth: isBluetoothAvailable(),
    compressionStream: typeof CompressionStream === 'function',
    shareFiles: Boolean(navigator.canShare),
    wakeLock: Boolean(navigator.wakeLock?.request),
    storagePersist: Boolean(navigator.storage?.persist),
  };
}

async function buildReport() {
  return JSON.stringify({
    app: 'whoop-app',
    version: APP_VERSION,
    createdAt: new Date().toISOString(),
    environment: environment(),
    storage: await storageInfo(),
    session: state.session?.report() ?? null,
    log: state.session?.logLines.slice(-200) ?? [],
  }, null, 2);
}

async function guarded(action) {
  state.busy = true;
  render();
  try {
    await action();
  } catch (error) {
    appendLog(`FEHLER: ${error.message ?? error}`);
  } finally {
    state.busy = false;
    render();
    refreshStorage().catch(() => {});
  }
}

function newSession() {
  const connection = new WhoopConnection();
  const session = new TestSession({ connection, db: state.db, appVersion: APP_VERSION });
  // A successful probe stays valid across reconnects within this page visit.
  session.probeSucceeded = Boolean(state.session?.probeSucceeded);
  session.addEventListener('log', (event) => appendLog(event.detail));
  session.addEventListener('change', render);
  connection.addEventListener('disconnected', () => {
    state.connected = false;
    setText('f-status', 'getrennt', true);
    render();
  });
  return session;
}

function wire() {
  $('btn-connect').addEventListener('click', () => {
    // requestDevice() must run inside the click, so no await before connect().
    state.session = newSession();
    setText('f-status', 'verbinde …');
    guarded(async () => {
      try {
        await state.session.connect();
        state.connected = true;
        setText('f-status', 'verbunden und gekoppelt');
      } catch (error) {
        setText('f-status', 'fehlgeschlagen', true);
        state.session.disconnect();
        throw error;
      }
    });
  });

  $('btn-disconnect').addEventListener('click', () => state.session?.disconnect());
  $('btn-probe').addEventListener('click', () => guarded(() => state.session.startDownload('probe')));
  $('btn-full').addEventListener('click', () => {
    if (!window.confirm('Voll-Download starten? Quittierte Blöcke löscht das Armband endgültig, sie liegen dann nur noch auf diesem iPhone.')) return;
    guarded(() => state.session.startDownload('full'));
  });
  $('btn-abort').addEventListener('click', () => state.session?.abortDownload().catch((e) => appendLog(`FEHLER: ${e.message}`)));
  $('chk-full').addEventListener('change', render);

  $('btn-export').addEventListener('click', () => guarded(async () => {
    setText('f-export', 'Export läuft …');
    await state.session?.persist();
    const started = Date.now();
    const result = await createExport(state.db, {
      appVersion: APP_VERSION,
      onProgress: (n) => setText('f-export', `Export läuft … ${n} Pakete`),
    });
    const counts = await verifyExport(result.file, result.compressed);
    const ok = counts.header === 1 && counts.session === result.sessions
      && counts.notification === result.notifications && counts.invalid === 0;
    state.exportFile = result.file;
    state.exportCreated = ok;
    const text = `${result.file.name}: ${formatBytes(result.file.size)}, ${result.sessions} Sitzungen, ${result.notifications} Pakete, ${result.compressed ? 'gzip' : 'unkomprimiert'}, ${formatDuration(Date.now() - started)}. Kontrolle: ${ok ? 'vollständig' : `FEHLER ${JSON.stringify(counts)}`}`;
    setText('f-export', text, !ok);
    appendLog(`Export: ${text}`);
  }));

  $('btn-share').addEventListener('click', async () => {
    if (!state.exportFile) return;
    try {
      const outcome = await shareFile(state.exportFile);
      appendLog(`Export ${outcome}`);
    } catch (error) {
      appendLog(`FEHLER beim Teilen: ${error.message}`);
    }
  });

  $('btn-persist').addEventListener('click', async () => {
    const result = await requestPersistentStorage();
    appendLog(`Dauerhafter Speicher: ${result.supported ? (result.persisted ? 'gewährt' : 'abgelehnt') : 'nicht unterstützt'}${result.error ? ` (${result.error})` : ''}`);
    await refreshStorage();
  });

  $('btn-copy').addEventListener('click', async () => {
    const report = await buildReport();
    try {
      await navigator.clipboard.writeText(report);
      appendLog('Messprotokoll in die Zwischenablage kopiert');
    } catch {
      // Fallback: show it so it can be selected by hand.
      $('log').textContent = report;
      appendLog('Kopieren nicht möglich, Messprotokoll steht oben zum Markieren');
    }
  });
}

async function main() {
  $('app-version').textContent = APP_VERSION;
  if (!isBluetoothAvailable()) $('no-bluetooth').hidden = false;
  wire();
  try {
    state.db = await openDb();
  } catch (error) {
    appendLog(`FEHLER: IndexedDB nicht verfügbar (${error.message ?? error})`);
  }
  appendLog(`Version ${APP_VERSION}, Web Bluetooth ${isBluetoothAvailable() ? 'vorhanden' : 'fehlt'}`);
  await refreshStorage().catch(() => {});
  render();
}

main();
