import { SOF, HEADER_SIZE, announcedFrameSize, parseFrame } from './frame.js';

// Upper bound for a single frame. Historical frames are about 1.9 KB; anything
// far above that means we locked onto garbage and must resync.
export const MAX_FRAME_SIZE = 8192;

/**
 * Turns a stream of BLE notifications from one characteristic into frames.
 * Large frames arrive in ~244-byte fragments; only the first one starts with
 * 0xAA. The length header tells how many bytes belong to the frame.
 */
export class Reassembler {
  /** @param {(frame: import('./frame.js').ParsedFrame) => void} onFrame */
  constructor(onFrame) {
    this.onFrame = onFrame;
    this.buffer = new Uint8Array(0);
    this.stats = { frames: 0, droppedBytes: 0, crcErrors: 0 };
  }

  /** @param {Uint8Array} chunk */
  push(chunk) {
    const merged = new Uint8Array(this.buffer.length + chunk.length);
    merged.set(this.buffer, 0);
    merged.set(chunk, this.buffer.length);
    this.buffer = merged;
    this.#drain();
  }

  reset() {
    this.stats.droppedBytes += this.buffer.length;
    this.buffer = new Uint8Array(0);
  }

  #drain() {
    for (;;) {
      if (this.buffer.length === 0) return;
      if (this.buffer[0] !== SOF) {
        this.#skipToNextSof(0);
        continue;
      }
      if (this.buffer.length < HEADER_SIZE) return;
      const size = announcedFrameSize(this.buffer);
      if (size === null || size > MAX_FRAME_SIZE) {
        this.#skipToNextSof(1);
        continue;
      }
      if (this.buffer.length < size) return;
      const frameBytes = this.buffer.slice(0, size);
      this.buffer = this.buffer.slice(size);
      let frame;
      try {
        frame = parseFrame(frameBytes);
      } catch {
        this.stats.crcErrors++;
        continue;
      }
      this.stats.frames++;
      this.onFrame(frame);
    }
  }

  /** Drop bytes until the next start byte at or after `from`. */
  #skipToNextSof(from) {
    let next = this.buffer.indexOf(SOF, from);
    if (next === -1) next = this.buffer.length;
    this.stats.droppedBytes += next;
    this.buffer = this.buffer.slice(next);
  }
}
