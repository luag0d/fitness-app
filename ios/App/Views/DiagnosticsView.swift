import BandKit
import SwiftUI

/// Technical sub page of "Armband": probe and full download by hand, details of the last
/// download, measurement report with log and the installed version. Taken over from the
/// former single screen.
struct DiagnosticsView: View {
    let model: AppModel

    @State private var confirmFull = false

    var body: some View {
        List {
            Section("Verbindung") {
                LabeledContent("Bluetooth", value: model.bluetooth.text)
                LabeledContent("Status", value: model.statusText)
                if let percent = model.report?.connection.batteryPercent,
                   model.phase == .ready || model.phase == .downloading {
                    LabeledContent("Akku", value: "\(Int(percent.rounded())) %")
                }
            }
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
            Section("Speicher") {
                if let error = model.storeError {
                    Text(error).foregroundStyle(Theme.rose)
                }
                LabeledContent("Gespeicherte Pakete", value: model.storedNotifications.map { "\($0)" } ?? "–")
            }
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
            Section("Installierter Stand") {
                LabeledContent("Version", value: AppInfo.version)
                LabeledContent("Build", value: AppInfo.build)
                LabeledContent("Commit", value: AppInfo.commit)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Diagnose")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .confirmationDialog("Voll-Download starten?", isPresented: $confirmFull, titleVisibility: .visible) {
            Button("Voll-Download starten") { model.startDownload(.full) }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Jeder Block wird erst gespeichert und dann quittiert. Quittierte Daten gibt das Armband frei. Das kann pro Tag Daten etliche Minuten dauern: App geöffnet und das iPhone in der Nähe lassen.")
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
                .foregroundStyle(Theme.amber)
        }
        if let projection = download.projection {
            LabeledContent("Hochrechnung pro Tag",
                           value: "\(DisplayFormat.duration(ms: projection.syncSecondsPerDay * 1000)), \(DisplayFormat.bytes(projection.bytesPerDay))")
        }
    }
}
