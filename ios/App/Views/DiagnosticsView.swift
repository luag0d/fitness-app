import BandKit
import SwiftUI

/// Technical sub page of the band sheet: probe and full download by hand, details of the
/// last download, measurement report with log and the installed version.
struct DiagnosticsView: View {
    let model: AppModel

    @State private var confirmFull = false
    @Environment(\.palette) private var palette

    var body: some View {
        PageScroll {
            Text("Diagnose")
                .serif(30, relativeTo: .title)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 14)
            connection
            download
            storage
            report
            SectionTitle("Installierter Stand")
            ListRow(label: "Version", value: AppInfo.version, showsRule: false)
            ListRow(label: "Build", value: AppInfo.build)
            ListRow(label: "Commit", value: AppInfo.commit)
            PageFooter()
        }
        .confirmationDialog("Voll-Download starten?", isPresented: $confirmFull, titleVisibility: .visible) {
            Button("Voll-Download starten") { model.startDownload(.full) }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Jeder Block wird erst gespeichert und dann quittiert. Quittierte Daten gibt das Armband frei. Das kann pro Tag Daten etliche Minuten dauern: App geöffnet und das iPhone in der Nähe lassen.")
        }
    }

    @ViewBuilder private var connection: some View {
        SectionTitle("Verbindung")
        ListRow(label: "Bluetooth", value: model.bluetooth.text, showsRule: false)
        ListRow(label: "Status", value: model.statusText)
        if let percent = model.report?.connection.batteryPercent,
           model.phase == .ready || model.phase == .downloading {
            ListRow(label: "Akku", value: "\(Int(percent.rounded())) %")
        }
    }

    @ViewBuilder private var download: some View {
        SectionTitle("Download")
        VStack(spacing: 10) {
            Button("Probe starten") { model.startDownload(.probe) }
                .buttonStyle(PrimaryButtonStyle(prominent: false))
                .disabled(model.phase != .ready)
            Button("Voll-Download starten …") { confirmFull = true }
                .buttonStyle(PrimaryButtonStyle(prominent: false))
                .disabled(model.phase != .ready)
            if model.phase == .downloading {
                Button(role: .destructive) {
                    model.abortDownload()
                } label: {
                    Text("Download abbrechen")
                        .foregroundStyle(palette.accent)
                }
                .buttonStyle(PrimaryButtonStyle(prominent: false))
            }
        }
        .padding(.top, 8)
        Note("Die Probe lädt einen Block und quittiert nichts. Der Voll-Download speichert jeden Block, bevor er quittiert wird.")
        if let latest = model.report?.latestDownload {
            SectionTitle("Letzter Download")
            DownloadDetails(download: latest)
        }
    }

    @ViewBuilder private var storage: some View {
        SectionTitle("Speicher")
        if let error = model.storeError {
            Text(error)
                .font(.note)
                .foregroundStyle(palette.accent)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 6)
        }
        ListRow(label: "Gespeicherte Pakete", value: model.storedNotifications.map(DisplayFormat.count) ?? "–", showsRule: false)
    }

    @ViewBuilder private var report: some View {
        SectionTitle("Messprotokoll")
        Button(model.reportCopied ? "Kopiert" : "Messprotokoll kopieren") { model.copyReport() }
            .buttonStyle(PrimaryButtonStyle(prominent: false))
            .padding(.top, 8)
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(model.log.suffix(60).reversed().enumerated()), id: \.offset) { entry in
                Text(entry.element)
                    .font(.caption.monospaced())
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .padding(.top, 14)
    }
}

private struct DownloadDetails: View {
    let download: DownloadSummary

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            progress
            measures
        }
    }

    @ViewBuilder private var progress: some View {
        ListRow(label: "Art", value: download.mode == .probe ? "Probe" : "Voll-Download", showsRule: false)
        if let trigger = download.trigger {
            ListRow(label: "Anlass", value: trigger.label)
        }
        ListRow(label: "Stand", value: download.endReason?.label ?? "läuft")
        ListRow(label: "Dauer", value: DisplayFormat.duration(ms: download.durationMs))
        ListRow(label: "Blöcke", value: "\(download.blocksCompleted) fertig, \(download.acksSent) quittiert")
    }

    @ViewBuilder private var measures: some View {
        ListRow(label: "Datensätze", value: "\(download.historicalRecords)")
        ListRow(label: "Pakete", value: "\(download.notifications) (\(DisplayFormat.bytes(download.bytes)))")
        if let rate = download.bytesPerSecond {
            ListRow(label: "Rate", value: "\(DisplayFormat.bytes(rate))/s")
        }
        if let first = download.firstRecord, let last = download.lastRecord {
            ListRow(label: "Zeitraum", value: "\(DisplayFormat.date(first)) – \(DisplayFormat.date(last))")
        }
        if let clock = download.clock, clock != .ok {
            ListRow(label: "Uhr des Armbands", labelColor: palette.accent) {
                Text(clock == .tooOld ? "zu alt" : "in der Zukunft")
                    .foregroundStyle(palette.accent)
            }
        }
        if let projection = download.projection {
            ListRow(label: "Hochrechnung pro Tag",
                    value: "\(DisplayFormat.duration(ms: projection.syncSecondsPerDay * 1000)), \(DisplayFormat.bytes(projection.bytesPerDay))")
        }
    }
}
