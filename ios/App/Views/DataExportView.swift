import BandKit
import SwiftUI

/// Sub page "Daten und Export" of the band sheet: size and count of the stored data, the
/// last complete export, the export with its check and the measurement report.
struct DataExportView: View {
    let model: AppModel

    @Environment(\.palette) private var palette

    var body: some View {
        PageScroll {
            Text("Daten und Export")
                .serif(30, relativeTo: .title)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 14)
            if let error = model.storeError {
                Text(error)
                    .font(.note)
                    .foregroundStyle(palette.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }
            SectionTitle("Speicher")
            storage
            SectionTitle("Export")
            VStack(alignment: .leading, spacing: 10) {
                Button(exportTitle) { model.createExport() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.storeError != nil || isExporting)
                exportState
                Button(model.reportCopied ? "Kopiert" : "Messprotokoll kopieren") { model.copyReport() }
                    .buttonStyle(PrimaryButtonStyle(prominent: false))
            }
            .padding(.top, 8)
            Note("Die Daten liegen nur auf diesem iPhone und sind von iCloud-Backups ausgenommen. Der Export ist die einzige Sicherung: über „Datei teilen“ mit „In Dateien sichern“ ablegen. „Letzter Export“ zählt ab dem Erstellen, gesichert ist er erst in Dateien. Verlässt du diese Seite, löscht die App die Exportdatei vom iPhone. „Messprotokoll kopieren“ kopiert den Bericht der letzten Verbindung, nur auf diesem iPhone und für 10 Minuten.")
            PageFooter()
        }
        .onAppear { model.keepExport() }
        .onDisappear { model.discardExport() }
    }

    private var storage: some View {
        VStack(alignment: .leading, spacing: 0) {
            ListRow(label: "Gespeichert", value: model.storedBytes.map { "\(DisplayFormat.megabytes($0)) MB" } ?? "–",
                    showsRule: false)
            ListRow(label: "Pakete", value: model.storedNotifications.map(DisplayFormat.count) ?? "–")
            lastExport
            ListRow(label: "Speicherort", value: "Auf diesem iPhone")
            ListRow(label: "Format", value: "NDJSON · gzip")
        }
    }

    /// Date and time of the last complete export; in the accent with a hint once one is due.
    private var lastExport: some View {
        let due = model.exportDue
        return ListRow(label: "Letzter Export", labelColor: due ? palette.accent : nil) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(model.lastExportAt.map(DisplayFormat.date) ?? "Noch kein Export")
                if due {
                    Text("Export empfohlen")
                        .font(.note)
                }
            }
            .foregroundStyle(due ? palette.accent : palette.text)
        }
    }

    private var isExporting: Bool {
        if case .running = model.export { return true }
        return false
    }

    private var exportTitle: String {
        switch model.export {
        case .none: "Exportieren"
        case .running: "Export läuft"
        case .ready, .failed: "Neu exportieren"
        }
    }

    @ViewBuilder private var exportState: some View {
        switch model.export {
        case .none:
            EmptyView()
        case let .running(count):
            HStack(spacing: 10) {
                ProgressView()
                    .tint(palette.muted)
                Text("Export läuft … \(DisplayFormat.count(count)) Pakete")
                    .font(.note)
                    .foregroundStyle(palette.muted)
            }
            .frame(minHeight: 44)
        case let .ready(result, check):
            ShareLink(item: result.url) {
                Label("Datei teilen (\(DisplayFormat.bytes(result.compressedBytes)))", systemImage: "square.and.arrow.up")
                    .font(.item)
                    .foregroundStyle(palette.cardAccent)
                    .frame(minHeight: 44)
            }
            Text(check.matches(result)
                 ? "Kontrolle: vollständig, \(check.notification) Pakete, \(check.session) Sitzungen"
                 : "Kontrolle: UNVOLLSTÄNDIG (\(check.notification) von \(result.notifications) Paketen, \(check.invalid) fehlerhafte Zeilen)")
                .font(.note)
                .foregroundStyle(check.matches(result) ? palette.muted : palette.accent)
                .fixedSize(horizontal: false, vertical: true)
        case let .failed(message):
            Text(message)
                .font(.note)
                .foregroundStyle(palette.accent)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
