import BandKit
import CoreBluetooth
import Foundation

/// A band found while scanning, or one the system already has connected.
struct DiscoveredBand: Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    /// nil for a band the system already has connected (no advertisement, no signal strength).
    var rssi: Int?
}

enum BluetoothState: Equatable, Sendable {
    case unknown
    case poweredOff
    case unauthorized
    case unsupported
    case poweredOn

    init(_ state: CBManagerState) {
        switch state {
        case .poweredOn: self = .poweredOn
        case .poweredOff: self = .poweredOff
        case .unauthorized: self = .unauthorized
        case .unsupported: self = .unsupported
        default: self = .unknown
        }
    }

    var text: String {
        switch self {
        case .unknown: "wird geprüft …"
        case .poweredOff: "aus"
        case .unauthorized: "nicht erlaubt (Einstellungen → Fitness Tracker)"
        case .unsupported: "nicht verfügbar"
        case .poweredOn: "an"
        }
    }
}

enum CentralEvent: Sendable {
    case state(BluetoothState)
    case discovered(DiscoveredBand)
    /// Services found and notifications on all three characteristics enabled.
    case connected(id: UUID, name: String, connectMs: Int)
    case disconnected(reason: String?)
    case log(String)
}

struct BLEError: LocalizedError, Sendable {
    let message: String
    var errorDescription: String? { message }
}

/// Core Bluetooth for exactly one band. All state lives on `queue`, Core Bluetooth
/// calls back on the same queue. Notifications go straight to the handler in arrival
/// order; until a handler is set they are buffered, so none gets lost.
final class BandCentral: NSObject, BandTransport, @unchecked Sendable {
    typealias NotificationHandler = @Sendable (Characteristic, [UInt8], Date) -> Void

    let events: AsyncStream<CentralEvent>
    private let eventSink: AsyncStream<CentralEvent>.Continuation
    private let queue = DispatchQueue(label: "fitness-tracker.ble", qos: .userInitiated)

    // CBUUID is immutable but not marked Sendable in every SDK.
    nonisolated(unsafe) private static let serviceUUID = CBUUID(string: BandUUID.service)
    nonisolated(unsafe) private static let writeUUID = CBUUID(string: BandUUID.write)
    nonisolated(unsafe) private static let notifyUUIDs: [CBUUID: Characteristic] = Dictionary(
        uniqueKeysWithValues: Characteristic.allCases.map { (CBUUID(string: $0.uuid), $0) }
    )
    private static let connectTimeout: TimeInterval = 20
    /// Generous, because the first confirmed write waits for the iOS pairing dialog.
    private static let writeTimeout: TimeInterval = 60

    // Everything below is only touched on `queue`.
    private var manager: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var notifying: Set<Characteristic> = []
    private var connectStartedAt: Date?
    private var ready = false
    private var connectAttempt = 0
    private var handler: NotificationHandler?
    private var buffered: [Buffered] = []
    private var confirmedWrites: [PendingWrite] = []
    private var unconfirmedWrites: [PendingWrite] = []
    private var nextWriteID = 0

    private struct Buffered {
        let characteristic: Characteristic
        let bytes: [UInt8]
        let receivedAt: Date
    }

    private struct PendingWrite {
        let id: Int
        let data: Data
        let continuation: CheckedContinuation<Void, any Error>
    }

    override init() {
        let (stream, sink) = AsyncStream.makeStream(of: CentralEvent.self)
        events = stream
        eventSink = sink
        super.init()
        queue.async {
            self.manager = CBCentralManager(delegate: self, queue: self.queue)
        }
    }

    // MARK: - Control (any thread)

    /// Sets the receiver of notifications. Buffered notifications are replayed first.
    func setNotificationHandler(_ newHandler: NotificationHandler?) {
        queue.async {
            if let newHandler {
                for item in self.buffered { newHandler(item.characteristic, item.bytes, item.receivedAt) }
            }
            self.buffered.removeAll()
            self.handler = newHandler
        }
    }

    /// Lists bands the system already has connected, then scans for advertising ones.
    func startScan() {
        queue.async {
            guard let manager = self.manager, manager.state == .poweredOn else {
                self.log("Suche nicht möglich: Bluetooth ist nicht an")
                return
            }
            for peripheral in manager.retrieveConnectedPeripherals(withServices: [Self.serviceUUID]) {
                self.eventSink.yield(.discovered(DiscoveredBand(id: peripheral.identifier,
                                                                name: peripheral.name ?? "Armband", rssi: nil)))
            }
            manager.scanForPeripherals(withServices: nil,
                                       options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
            self.log("Suche gestartet")
        }
    }

    func stopScan() {
        queue.async {
            guard let manager = self.manager, manager.isScanning else { return }
            manager.stopScan()
        }
    }

    func connect(to id: UUID) {
        queue.async {
            guard let manager = self.manager, manager.state == .poweredOn else {
                self.eventSink.yield(.disconnected(reason: "Bluetooth ist nicht an"))
                return
            }
            guard self.peripheral == nil else {
                self.log("Schon verbunden oder beim Verbinden")
                return
            }
            if manager.isScanning { manager.stopScan() }
            guard let peripheral = manager.retrievePeripherals(withIdentifiers: [id]).first else {
                self.eventSink.yield(.disconnected(reason: "Armband nicht bekannt, bitte neu suchen"))
                return
            }
            self.connectAttempt += 1
            let attempt = self.connectAttempt
            self.peripheral = peripheral
            peripheral.delegate = self
            self.connectStartedAt = Date()
            self.log("Verbinde mit \(peripheral.name ?? "Armband") …")
            manager.connect(peripheral)
            self.queue.asyncAfter(deadline: .now() + Self.connectTimeout) {
                guard self.connectAttempt == attempt, self.peripheral != nil, !self.ready else { return }
                self.drop("Keine Verbindung nach \(Int(Self.connectTimeout)) s")
            }
        }
    }

    func disconnect() {
        queue.async {
            guard self.peripheral != nil else { return }
            self.drop(nil)
        }
    }

    // MARK: - BandTransport

    func write(_ bytes: [UInt8], withResponse: Bool) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            queue.async { self.performWrite(Data(bytes), withResponse: withResponse, continuation) }
        }
    }

    private func performWrite(_ data: Data, withResponse: Bool, _ continuation: CheckedContinuation<Void, any Error>) {
        guard let peripheral, let characteristic = writeCharacteristic, peripheral.state == .connected else {
            continuation.resume(throwing: BLEError(message: "Nicht verbunden"))
            return
        }
        nextWriteID += 1
        let write = PendingWrite(id: nextWriteID, data: data, continuation: continuation)
        // Like the web app: confirmed write if asked for or if the band offers nothing else.
        let confirmed = withResponse || !characteristic.properties.contains(.writeWithoutResponse)
        if confirmed {
            confirmedWrites.append(write)
            peripheral.writeValue(data, for: characteristic, type: .withResponse)
            let id = write.id
            queue.asyncAfter(deadline: .now() + Self.writeTimeout) {
                guard self.confirmedWrites.contains(where: { $0.id == id }) else { return }
                // Confirmations arrive in order; after a lost one the order is unknown, so drop the link.
                self.drop("Schreibzugriff ohne Bestätigung nach \(Int(Self.writeTimeout)) s")
            }
        } else {
            unconfirmedWrites.append(write)
            sendUnconfirmedWrites()
        }
    }

    private func sendUnconfirmedWrites() {
        guard let peripheral, let characteristic = writeCharacteristic else { return }
        while !unconfirmedWrites.isEmpty, peripheral.canSendWriteWithoutResponse {
            let write = unconfirmedWrites.removeFirst()
            peripheral.writeValue(write.data, for: characteristic, type: .withoutResponse)
            write.continuation.resume()
        }
    }

    // MARK: - Helpers (on queue)

    private func log(_ text: String) {
        eventSink.yield(.log(text))
    }

    /// Ends the current connection (or attempt), fails pending writes and reports it once.
    private func drop(_ reason: String?) {
        guard let peripheral else { return }
        self.peripheral = nil
        manager?.cancelPeripheralConnection(peripheral)
        let error = BLEError(message: reason ?? "Verbindung getrennt")
        for write in confirmedWrites + unconfirmedWrites { write.continuation.resume(throwing: error) }
        confirmedWrites.removeAll()
        unconfirmedWrites.removeAll()
        writeCharacteristic = nil
        notifying.removeAll()
        ready = false
        connectStartedAt = nil
        handler = nil
        buffered.removeAll()
        eventSink.yield(.disconnected(reason: reason))
    }

    private func isCurrent(_ peripheral: CBPeripheral) -> Bool {
        self.peripheral?.identifier == peripheral.identifier
    }
}

// MARK: - CBCentralManagerDelegate

extension BandCentral: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        eventSink.yield(.state(BluetoothState(central.state)))
        if central.state != .poweredOn, peripheral != nil {
            drop("Bluetooth ist nicht mehr an")
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let advertisedName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = peripheral.name ?? advertisedName
        let services = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
        guard BandAdvertisement.matches(name: name, serviceUUIDs: services.map(\.uuidString)) else { return }
        eventSink.yield(.discovered(DiscoveredBand(id: peripheral.identifier, name: name ?? "Armband",
                                                   rssi: RSSI.intValue)))
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard isCurrent(peripheral) else { return }
        log("Verbunden, suche Dienste")
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral,
                        error: (any Error)?) {
        guard isCurrent(peripheral) else { return }
        drop("Verbindung fehlgeschlagen: \(error?.localizedDescription ?? "unbekannt")")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral,
                        error: (any Error)?) {
        guard isCurrent(peripheral) else { return }
        drop(error.map { "Verbindung getrennt: \($0.localizedDescription)" } ?? "Verbindung vom Armband getrennt")
    }
}

// MARK: - CBPeripheralDelegate

extension BandCentral: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        guard isCurrent(peripheral) else { return }
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == Self.serviceUUID }) else {
            drop("Dienst des Armbands nicht gefunden\(error.map { ": \($0.localizedDescription)" } ?? "")")
            return
        }
        peripheral.discoverCharacteristics([Self.writeUUID] + Array(Self.notifyUUIDs.keys), for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService,
                    error: (any Error)?) {
        guard isCurrent(peripheral) else { return }
        let characteristics = service.characteristics ?? []
        guard error == nil,
              let write = characteristics.first(where: { $0.uuid == Self.writeUUID }),
              Self.notifyUUIDs.keys.allSatisfy({ uuid in characteristics.contains { $0.uuid == uuid } })
        else {
            drop("Charakteristiken des Armbands unvollständig\(error.map { ": \($0.localizedDescription)" } ?? "")")
            return
        }
        writeCharacteristic = write
        for characteristic in characteristics where Self.notifyUUIDs[characteristic.uuid] != nil {
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic,
                    error: (any Error)?) {
        guard isCurrent(peripheral), let kind = Self.notifyUUIDs[characteristic.uuid] else { return }
        if let error {
            drop("Benachrichtigungen für \(kind.rawValue) nicht möglich: \(error.localizedDescription)")
            return
        }
        guard characteristic.isNotifying else { return }
        notifying.insert(kind)
        guard notifying.count == Characteristic.allCases.count, !ready else { return }
        ready = true
        let connectMs = connectStartedAt.map { Int(Date().timeIntervalSince($0) * 1000) } ?? 0
        eventSink.yield(.connected(id: peripheral.identifier, name: peripheral.name ?? "Armband",
                                   connectMs: connectMs))
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic,
                    error: (any Error)?) {
        guard isCurrent(peripheral), let kind = Self.notifyUUIDs[characteristic.uuid] else { return }
        if let error {
            log("Fehler bei Benachrichtigung \(kind.rawValue): \(error.localizedDescription)")
            return
        }
        guard let value = characteristic.value else { return }
        let bytes = [UInt8](value)
        let now = Date()
        if let handler {
            handler(kind, bytes, now)
        } else if buffered.count < 10_000 {
            buffered.append(Buffered(characteristic: kind, bytes: bytes, receivedAt: now))
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic,
                    error: (any Error)?) {
        guard isCurrent(peripheral), !confirmedWrites.isEmpty else { return }
        let write = confirmedWrites.removeFirst()
        if let error {
            write.continuation.resume(throwing: error)
        } else {
            write.continuation.resume()
        }
    }

    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        guard isCurrent(peripheral) else { return }
        sendUnconfirmedWrites()
    }
}
