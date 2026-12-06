// Frame layout of the WHOOP 4.0 protocol (see docs/protokoll.md):
//
//   AA | len u16 LE | crc8(len bytes) | type | seq | cmd | payload … | crc32 LE
//
// `len` counts the inner part (type, seq, cmd, payload) plus the 4 CRC32 bytes.
// The full frame is therefore 4 + len bytes long.

export const SOF = 0xaa;
export const HEADER_SIZE = 4; // SOF + len (2) + crc8
export const MIN_FRAME_SIZE = HEADER_SIZE + 3 + 4; // header + type/seq/cmd + crc32

export const PacketType = Object.freeze({
  COMMAND: 35,
  COMMAND_RESPONSE: 36,
  REALTIME_DATA: 40,
  REALTIME_RAW_DATA: 43,
  HISTORICAL_DATA: 47,
  EVENT: 48,
  METADATA: 49,
});

// CRC-8, polynomial 0x07, init 0x00, no reflection, no final xor.
const CRC8_TABLE = (() => {
  const table = new Uint8Array(256);
  for (let i = 0; i < 256; i++) {
    let c = i;
    for (let bit = 0; bit < 8; bit++) {
      c = c & 0x80 ? ((c << 1) ^ 0x07) & 0xff : (c << 1) & 0xff;
    }
    table[i] = c;
  }
  return table;
})();

/** @param {ArrayLike<number>} bytes */
export function crc8(bytes) {
  let crc = 0;
  for (let i = 0; i < bytes.length; i++) crc = CRC8_TABLE[crc ^ bytes[i]];
  return crc;
}

// CRC-32 as used by zlib (reflected, polynomial 0xEDB88320).
const CRC32_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let c = i;
    for (let bit = 0; bit < 8; bit++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[i] = c >>> 0;
  }
  return table;
})();

/** @param {ArrayLike<number>} bytes */
export function crc32(bytes) {
  let crc = 0xffffffff;
  for (let i = 0; i < bytes.length; i++) crc = CRC32_TABLE[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

/**
 * Build a complete frame.
 * @param {number} type packet type
 * @param {number} seq sequence byte (0–255)
 * @param {number} cmd command byte
 * @param {ArrayLike<number>} payload
 * @returns {Uint8Array}
 */
export function buildFrame(type, seq, cmd, payload = []) {
  const innerLength = 3 + payload.length;
  const length = innerLength + 4;
  const frame = new Uint8Array(HEADER_SIZE + length);
  frame[0] = SOF;
  frame[1] = length & 0xff;
  frame[2] = (length >>> 8) & 0xff;
  frame[3] = crc8(frame.subarray(1, 3));
  frame[4] = type & 0xff;
  frame[5] = seq & 0xff;
  frame[6] = cmd & 0xff;
  frame.set(payload, 7);
  const inner = frame.subarray(4, 4 + innerLength);
  const checksum = crc32(inner);
  const view = new DataView(frame.buffer);
  view.setUint32(4 + innerLength, checksum, true);
  return frame;
}

/**
 * Total frame size announced by a header, or null if the header is unusable.
 * @param {ArrayLike<number>} bytes at least 4 bytes starting with SOF
 */
export function announcedFrameSize(bytes) {
  if (bytes.length < HEADER_SIZE || bytes[0] !== SOF) return null;
  const lengthBytes = [bytes[1], bytes[2]];
  if (crc8(lengthBytes) !== bytes[3]) return null;
  const length = bytes[1] | (bytes[2] << 8);
  if (length < 7) return null;
  return HEADER_SIZE + length;
}

/**
 * @typedef {object} ParsedFrame
 * @property {number} type
 * @property {number} seq
 * @property {number} cmd
 * @property {Uint8Array} payload
 * @property {Uint8Array} bytes the complete frame
 */

/**
 * Validate and split a complete frame. Throws on malformed input.
 * @param {Uint8Array} bytes
 * @returns {ParsedFrame}
 */
export function parseFrame(bytes) {
  const size = announcedFrameSize(bytes);
  if (size === null) throw new Error('Ungültiger Frame-Kopf');
  if (bytes.length !== size) throw new Error(`Frame-Länge ${bytes.length} statt ${size}`);
  const inner = bytes.subarray(4, size - 4);
  const expected = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength).getUint32(size - 4, true);
  if (crc32(inner) !== expected) throw new Error('CRC32 stimmt nicht');
  return {
    type: bytes[4],
    seq: bytes[5],
    cmd: bytes[6],
    payload: bytes.subarray(7, size - 4),
    bytes,
  };
}

/** @param {ArrayLike<number>} bytes */
export function toHex(bytes) {
  let out = '';
  for (let i = 0; i < bytes.length; i++) out += bytes[i].toString(16).padStart(2, '0');
  return out;
}

/** @param {string} hex */
export function fromHex(hex) {
  const clean = hex.replace(/\s+/g, '');
  if (clean.length % 2 !== 0) throw new Error('Hex-String mit ungerader Länge');
  const out = new Uint8Array(clean.length / 2);
  for (let i = 0; i < out.length; i++) out[i] = parseInt(clean.slice(i * 2, i * 2 + 2), 16);
  return out;
}
