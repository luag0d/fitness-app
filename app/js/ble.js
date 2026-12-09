// Thin wrapper around Web Bluetooth for the WHOOP 4.0.
// All GATT operations go through one queue, because Web Bluetooth rejects
// overlapping operations ("GATT operation already in progress").

const base = (n) => `6108000${n}-8d6d-82b8-614a-1c8cb0f8dcc6`;

export const Uuid = Object.freeze({
  service: base(1),
  write: base(2),
  cmd: base(3),
  event: base(4),
  data: base(5),
});

/** Characteristics we subscribe to, with the short name used in storage. */
export const NOTIFY_CHARACTERISTICS = Object.freeze([
  { name: 'cmd', uuid: Uuid.cmd },
  { name: 'event', uuid: Uuid.event },
  { name: 'data', uuid: Uuid.data },
]);

export function isBluetoothAvailable() {
  return typeof navigator !== 'undefined' && Boolean(navigator.bluetooth?.requestDevice);
}

export class WhoopConnection extends EventTarget {
  constructor() {
    super();
    /** @type {BluetoothDevice|null} */
    this.device = null;
    this.server = null;
    this.writeCharacteristic = null;
    this.batteryCharacteristic = null;
    /** @type {Map<string, BluetoothRemoteGATTCharacteristic>} */
    this.notifyCharacteristics = new Map();
    this.queue = Promise.resolve();
    this.onDisconnected = () => this.dispatchEvent(new Event('disconnected'));
  }

  get connected() {
    return Boolean(this.server?.connected);
  }

  /** Must be called directly from a click handler (user gesture). */
  async requestDevice() {
    this.device = await navigator.bluetooth.requestDevice({
      filters: [{ services: [Uuid.service] }, { namePrefix: 'WHOOP' }],
      optionalServices: [Uuid.service, 'battery_service'],
    });
    this.device.addEventListener('gattserverdisconnected', this.onDisconnected);
    return this.device;
  }

  async connect() {
    if (!this.device) throw new Error('Kein Gerät ausgewählt');
    this.server = await this.device.gatt.connect();
    const service = await this.server.getPrimaryService(Uuid.service);
    this.writeCharacteristic = await service.getCharacteristic(Uuid.write);
    this.notifyCharacteristics.clear();
    for (const { name, uuid } of NOTIFY_CHARACTERISTICS) {
      this.notifyCharacteristics.set(name, await service.getCharacteristic(uuid));
    }
    try {
      const battery = await this.server.getPrimaryService('battery_service');
      this.batteryCharacteristic = await battery.getCharacteristic('battery_level');
    } catch {
      this.batteryCharacteristic = null;
    }
  }

  /**
   * Subscribe to one characteristic.
   * @param {string} name 'cmd' | 'event' | 'data'
   * @param {(bytes: Uint8Array, receivedAt: number) => void} handler
   */
  async subscribe(name, handler) {
    const characteristic = this.notifyCharacteristics.get(name);
    if (!characteristic) throw new Error(`Charakteristik ${name} fehlt`);
    if (!characteristic._whoopHandler) {
      characteristic._whoopHandler = (event) => {
        const view = event.target.value;
        const bytes = new Uint8Array(view.buffer.slice(view.byteOffset, view.byteOffset + view.byteLength));
        handler(bytes, Date.now());
      };
      characteristic.addEventListener('characteristicvaluechanged', characteristic._whoopHandler);
    }
    await this.#enqueue(() => characteristic.startNotifications());
  }

  /**
   * Write a frame to the command characteristic.
   * @param {Uint8Array} frame
   * @param {{withResponse?: boolean}} options confirmed writes are needed for bonding and acks
   */
  write(frame, { withResponse = false } = {}) {
    const characteristic = this.writeCharacteristic;
    if (!characteristic) return Promise.reject(new Error('Nicht verbunden'));
    const canWriteWithout = characteristic.properties?.writeWithoutResponse;
    return this.#enqueue(() =>
      withResponse || !canWriteWithout
        ? characteristic.writeValueWithResponse(frame)
        : characteristic.writeValueWithoutResponse(frame),
    );
  }

  /** Standard BLE battery level (0x2A19), or null if unavailable. */
  async readStandardBattery() {
    if (!this.batteryCharacteristic) return null;
    const view = await this.#enqueue(() => this.batteryCharacteristic.readValue());
    return view.getUint8(0);
  }

  disconnect() {
    if (this.server?.connected) this.server.disconnect();
  }

  #enqueue(operation) {
    const run = this.queue.then(operation, operation);
    this.queue = run.catch(() => {});
    return run;
  }
}
