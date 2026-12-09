import BandKit
import SwiftUI

/// Connect, automatic sync in the background (step 4), probe and full download by hand,
/// storage, export and the measurement report. Values are own approximations, not
/// medical readings.
struct ContentView: View {
    let model: AppModel
    @State private var confirmFull = false

    var body: some View {
        NavigationStack {
            List {
                BandSection(model: model)
                AutoSyncSection(model: model)
                DownloadSection(model: model, confirmFull: $confirmFull)
                StorageSection(model: model)
                LogSection(model: model)
                Section("Installierter Stand") {
                    LabeledContent("Version", value: AppInfo.version)
                    LabeledContent("Build", value: AppInfo.build)
                    LabeledContent("Commit", value: AppInfo.commit)
                }
            }
            .navigationTitle("Fitness Tracker")
            .confirmationDialog("Voll-Download starten?", isPresented: $confirmFull, titleVisibility: .visible) {
                Button("Voll-Download starten") { model.startDownload(.full) }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Jeder Block wird erst gespeichert und dann quittiert. Quittierte Daten gibt das Armband frei. Das kann pro Tag Daten etliche Minuten dauern: App geöffnet und das iPhone in der Nähe lassen.")
            }
        }
    }
}

private struct BandSection: View {
    let model: AppModel

    var body: some View {
        Section {
            LabeledContent("Bluetooth", value: model.bluetooth.text)
            LabeledContent("Status", value: model.statusText)
            if let percent = model.report?.connection.batteryPercent, model.phase == .ready || model.phase == .downloading {
                LabeledContent("Akku", value: "\(Int(percent.rounded())) %")
            }
            switch model.phase {
            case .idle:
                if let band = model.rememberedBand {
                    Button("Mit \(band.name) verbinden") { model.connectRemembered() }
                        .disabled(model.bluetooth != .poweredOn)
                }
                Button(model.rememberedBand == nil ? "Armband suchen" : "Anderes Armband suchen") { model.startScan() }
                    .disabled(model.bluetooth != .poweredOn)
            case .scanning:
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Suche … Armband in die Nähe halten")
                        .foregroundStyle(.secondary)
                }
                ForEach(model.discovered) { band in
                    Button {
                        model.connect(to: band)
                    } label: {
                        LabeledContent(band.name, value: band.rssi.map { "\($0) dBm" } ?? "schon verbunden")
                    }
                }
                Button("Suche beenden") { model.stopScan() }
            case .connecting, .preparing:
                HStack(spacing: 12) {
                    ProgressView()
                    Text(model.statusText)
                        .foregroundStyle(.secondary)
                }
                Button("Abbrechen", role: .destructive) { model.disconnect() }
            case .ready, .downloading:
                Button("Trennen", role: .destructive) { model.disconnect() }
                    .disabled(model.phase == .downloading)
            }
        } header: {
            Text("Armband")
        } footer: {
            Text("Beim ersten Verbinden fragt iOS nach dem Koppeln. Danach merkt sich die App das Armband.")
        }
    }
}

private struct AutoSyncSection: View {
    let model: AppModel

    var body: some View {
        Section {
            Toggle("Automatisch synchronisieren", isOn: Binding(
                get: { model.autoSync },
                set: { model.setAutoSync($0) }
            ))
            .disabled(model.rememberedBand == nil)
            LabeledContent("Letzter Sync",
                           value: model.lastCompletedSyncAt.map { $0.formatted(.relative(presentation: .named)) } ?? "noch keiner")
            ForEach(Array(model.recentSyncs.enumerated()), id: \.offset) { entry in
                SyncRow(download: entry.element)
            }
        } header: {
            Text("Automatischer Sync")
        } footer: {
            Text("Die App hält die Verbindung und lädt bei jeder Gelegenheit, im Hintergrund höchstens alle 30 Minuten. Die App nicht im App-Umschalter wegwischen, sonst weckt iOS sie nicht mehr. „Trennen“ schaltet den automatischen Sync aus.")
        }
    }
}

private struct SyncRow: View {
    let download: DownloadSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(DisplayFormat.date(download.startedAt))
                Spacer()
                Text(download.trigger?.label ?? "–")
                    .foregroundStyle(.secondary)
            }
            Text("\(download.historicalRecords) Datensätze in \(DisplayFormat.duration(ms: download.durationMs)), \(download.endReason?.label ?? "läuft")")
                .font(.caption)
                .foregroundStyle(download.endReason == .completed || download.endReason == .idle ? Color.secondary : Color.orange)
        }
    }
}

private struct DownloadSection: View {
    let model: AppModel
    @Binding var confirmFull: Bool

    var body: some View {
        Section {
            Button("Probe starten") { model.startDownload(.probe) }
                .disabled(model.phase != .ready)
            Button("Voll-Download starten …") { confirmFull = true }
                .disabled(model.phase != .ready)
            if model.phase == .downloading {
                Button("Download abbrechen", role: .destructive) { model.abortDownload() }
            }
            if let download = model.report?.latestDownload {
                DownloadDetails(download: download)
            }
        } header: {
            Text("Download")
        } footer: {
            Text("Die Probe lädt einen Block und quittiert nichts. Der Voll-Download speichert jeden Block, bevor er quittiert wird.")
        }
    }
}

private struct DownloadDetails: View {
    let download: DownloadSummary

    var body: some View {
        LabeledContent("Art", value: download.mode == .probe ? "Probe" : "Voll-Download")
        if let trigger = download.trigger {
            LabeledContent("Anlass", value: trigger.label)
        }
        LabeledContent("Stand", value: download.endReason?.label ?? "läuft")
        LabeledContent("Dauer", value: DisplayFormat.duration(ms: download.durationMs))
        LabeledContent("Blöcke", value: "\(download.blocksCompleted) fertig, \(download.acksSent) quittiert")
        LabeledContent("Datensätze", value: "\(download.historicalRecords)")
        LabeledContent("Pakete", value: "\(download.notifications) (\(DisplayFormat.bytes(download.bytes)))")
        if let rate = download.bytesPerSecond {
            LabeledContent("Rate", value: "\(DisplayFormat.bytes(rate))/s")
        }
        if let first = download.firstRecord, let last = download.lastRecord {
            LabeledContent("Zeitraum", value: "\(DisplayFormat.date(first)) – \(DisplayFormat.date(last))")
        }
        if let clock = download.clock, clock != .ok {
            LabeledContent("Uhr des Armbands", value: clock == .tooOld ? "zu alt" : "in der Zukunft")
                .foregroundStyle(.orange)
        }
        if let projection = download.projection {
            LabeledContent("Hochrechnung pro Tag",
                           value: "\(DisplayFormat.duration(ms: projection.syncSecondsPerDay * 1000)), \(DisplayFormat.bytes(projection.bytesPerDay))")
        }
    }
}

private struct StorageSection: View {
    let model: AppModel

    var body: some View {
        Section {
            if let error = model.storeError {
                Text(error).foregroundStyle(.red)
            }
            LabeledContent("Gespeicherte Pakete", value: model.storedNotifications.map { "\($0)" } ?? "–")
            switch model.export {
            case .none:
                Button("Export erstellen") { model.createExport() }
                    .disabled(model.storeError != nil)
            case let .running(count):
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Export läuft … \(count) Pakete")
                        .foregroundStyle(.secondary)
                }
            case let .ready(result, check):
                ShareLink(item: result.url) {
                    Label("Datei teilen (\(DisplayFormat.bytes(result.compressedBytes)))", systemImage: "square.and.arrow.up")
                }
                Text(check.matches(result)
                     ? "Kontrolle: vollständig, \(check.notification) Pakete, \(check.session) Sitzungen"
                     : "Kontrolle: UNVOLLSTÄNDIG (\(check.notification) von \(result.notifications) Paketen, \(check.invalid) fehlerhafte Zeilen)")
                    .foregroundStyle(check.matches(result) ? Color.secondary : Color.red)
                Button("Neuen Export erstellen") { model.createExport() }
            case let .failed(message):
                Text(message).foregroundStyle(.red)
                Button("Export erneut versuchen") { model.createExport() }
            }
        } header: {
            Text("Speicher")
        } footer: {
            Text("Die Daten liegen nur auf diesem iPhone und sind von iCloud-Backups ausgenommen. Den Export über „In Dateien sichern“ ablegen.")
        }
    }
}

private struct LogSection: View {
    let model: AppModel

    var body: some View {
        Section {
            Button(model.reportCopied ? "Kopiert" : "Messprotokoll kopieren") { model.copyReport() }
            ForEach(Array(model.log.suffix(60).reversed().enumerated()), id: \.offset) { entry in
                Text(entry.element)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
        } header: {
            Text("Messprotokoll")
        } footer: {
            Text("Eigene Näherungen, kein Medizinprodukt.")
        }
    }
}

enum DisplayFormat {
    static func duration(ms: Int) -> String {
        if ms < 1000 { return "\(ms) ms" }
        let seconds = ms / 1000
        if seconds < 60 { return "\(seconds) s" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes) min \(seconds % 60) s" }
        return "\(minutes / 60) h \(minutes % 60) min"
    }

    static func bytes(_ count: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(count), countStyle: .file)
    }

    static func date(_ date: Date) -> String {
        date.formatted(date: .numeric, time: .shortened)
    }
}
