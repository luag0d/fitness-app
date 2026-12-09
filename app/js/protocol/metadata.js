import { PacketType } from './frame.js';

export const MetaType = Object.freeze({
  HISTORY_START: 1,
  HISTORY_END: 2,
  HISTORY_COMPLETE: 3,
});

// Offsets are positions in the complete frame (SOF = offset 0).
const HISTORY_END_UNIX = 7; // u32 LE, start of payload
const HISTORY_END_TRIM = 17; // u32 LE, first word of the ack data
const ACK_DATA_START = 17;
const ACK_DATA_LENGTH = 8;
const HISTORICAL_UNIX = 11; // u32 LE
const HISTORICAL_HEART_RATE = 21; // u8

const u32 = (bytes, offset) =>
  new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength).getUint32(offset, true);

/**
 * Metadata type (HISTORY_START, HISTORY_END, HISTORY_COMPLETE) or null.
 * @param {import('./frame.js').ParsedFrame} frame
 */
export function metaType(frame) {
  return frame.type === PacketType.METADATA ? frame.cmd : null;
}

/**
 * @param {import('./frame.js').ParsedFrame} frame a HISTORY_END frame
 * @returns {{unix: number, trim: number, ackData: Uint8Array}}
 */
export function parseHistoryEnd(frame) {
  if (metaType(frame) !== MetaType.HISTORY_END) throw new Error('Kein HISTORY_END-Frame');
  const bytes = frame.bytes;
  // The ack data must lie completely before the trailing CRC32.
  if (bytes.length < ACK_DATA_START + ACK_DATA_LENGTH + 4) throw new Error('HISTORY_END zu kurz');
  return {
    unix: u32(bytes, HISTORY_END_UNIX),
    trim: u32(bytes, HISTORY_END_TRIM),
    ackData: bytes.slice(ACK_DATA_START, ACK_DATA_START + ACK_DATA_LENGTH),
  };
}

/**
 * Timestamp and heart rate of a HISTORICAL_DATA frame, or null for other frames.
 * @param {import('./frame.js').ParsedFrame} frame
 */
export function parseHistoricalHeader(frame) {
  if (frame.type !== PacketType.HISTORICAL_DATA) return null;
  if (frame.bytes.length < HISTORICAL_HEART_RATE + 1 + 4) return null;
  return {
    unix: u32(frame.bytes, HISTORICAL_UNIX),
    heartRate: frame.bytes[HISTORICAL_HEART_RATE],
    version: frame.seq,
  };
}

/**
 * Battery percentage from a GET_BATTERY_LEVEL response (u16 at payload offset 2, ×10).
 * @param {import('./frame.js').ParsedFrame} frame
 */
export function parseBatteryResponse(frame) {
  if (frame.type !== PacketType.COMMAND_RESPONSE || frame.payload.length < 4) return null;
  const raw = frame.payload[2] | (frame.payload[3] << 8);
  return raw <= 1000 ? raw / 10 : null;
}

// Plausible window for the strap clock: not before the WHOOP 4.0 launch, not in the future.
const EARLIEST_PLAUSIBLE = Date.UTC(2021, 0, 1) / 1000;

/**
 * Judge whether timestamps from the strap look like a running real-time clock.
 * A strap that lost its clock stops logging biometrics (see docs/protokoll.md).
 * @param {number} unix strap timestamp in seconds
 * @param {number} nowUnix phone time in seconds
 */
export function clockPlausibility(unix, nowUnix) {
  if (unix < EARLIEST_PLAUSIBLE) return 'zu-alt';
  if (unix > nowUnix + 300) return 'in-zukunft';
  return 'ok';
}
