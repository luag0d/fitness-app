import { buildFrame, PacketType } from './frame.js';

// Whitelist of commands this app may send. Everything else is refused, so
// reboot, firmware update, ship mode or force trim can never go out by mistake.
export const Command = Object.freeze({
  SET_CLOCK: 10,
  ABORT_HISTORICAL_TRANSMITS: 20,
  SEND_HISTORICAL_DATA: 22,
  HISTORICAL_DATA_RESULT: 23,
  GET_BATTERY_LEVEL: 26,
  GET_DATA_RANGE: 34,
  GET_HELLO_HARVARD: 35,
  SEND_R10_R11_REALTIME: 63,
  GET_ADVERTISING_NAME_HARVARD: 76,
});

const ALLOWED = new Set(Object.values(Command));

export const CommandName = Object.freeze(
  Object.fromEntries(Object.entries(Command).map(([name, value]) => [value, name])),
);

/**
 * Build a command frame. Throws for any command outside the whitelist.
 * @param {number} cmd
 * @param {number} seq
 * @param {ArrayLike<number>} payload
 */
export function buildCommand(cmd, seq, payload = [0x00]) {
  if (!ALLOWED.has(cmd)) throw new Error(`Command ${cmd} ist nicht freigegeben`);
  return buildFrame(PacketType.COMMAND, seq, cmd, payload);
}

/**
 * SET_CLOCK payload: unix seconds as u32 LE, followed by 4 zero bytes.
 * @param {number} unixSeconds
 */
export function setClockPayload(unixSeconds) {
  const payload = new Uint8Array(8);
  new DataView(payload.buffer).setUint32(0, unixSeconds >>> 0, true);
  return payload;
}

/**
 * HISTORICAL_DATA_RESULT payload: 0x01 followed by the 8 ack bytes taken from
 * the HISTORY_END frame. Sending it lets the strap free that block for good.
 * @param {Uint8Array} ackData exactly 8 bytes
 */
export function historyAckPayload(ackData) {
  if (ackData.length !== 8) throw new Error('Quittung braucht genau 8 Bytes');
  const payload = new Uint8Array(9);
  payload[0] = 0x01;
  payload.set(ackData, 1);
  return payload;
}
