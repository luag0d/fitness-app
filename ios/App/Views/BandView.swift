import BandKit
import SwiftUI

/// Connection, automatic sync, last syncs, data and export. Everything here is real
/// data from `AppModel`; the technical details are on the sub page "Diagnose".
struct BandView: View {
    let model: AppModel
    let onOpenSettings: () -> Void

    @State private var confirmDisconnect = false

    var body: some View {
        NavigationStack {
            ScreenScroll {
                ScreenHeader(subtitle: model.rememberedBand?.name ?? "WHOOP 4.0", title: "Armband")
                ConnectionCard(model: model)
                if model.phase == .scanning {
                    ScanCard(model: model)
                }
                autoSyncCard
                if !model.recentSyncs.isEmpty {
                    RecentSyncsCard(syncs: Array(model.recentSyncs.prefix(5)))
                }
                DataCard(model: model)
                settingsCard
                FootNote(text: "Kein Server, keine Cloud. Alles bleibt auf dem Gerät.")
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .confirmationDialog("Armband trennen?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
            Button("Trennen", role: .destructive) { model.disconnect() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Der automatische Sync wird dabei ausgeschaltet.")
        }
    }

    private var autoSyncCard: some View {
        Card {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Automatisch synchronisieren")
                        .font(.cardHeadline)
                        .foregroundStyle(Theme.text)
                    Text("Lädt neue Daten, sobald das Armband in Reichweite ist, im Hintergrund höchstens alle 15 Minuten.")
                        .font(.note)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                ThemedToggle(label: "Automatisch synchronisieren", isOn: Binding(
                    get: { model.autoSync },
                    set: { model.setAutoSync($0) }
                ))
                .disabled(model.rememberedBand == nil)
            }
            CardNote(text: "Die App nicht im App-Umschalter wegwischen, sonst weckt iOS sie nicht mehr. „Armband trennen“ schaltet den automatischen Sync aus.")
        }
    }

    private var settingsCard: some View {
        Card(spacing: 0) {
            Text("Einstellungen")
                .font(.label)
                .foregroundStyle(Theme.secondary)
                .padding(.bottom, 6)
            Button(action: onOpenSettings) {
                SettingsRow(label: "Profil und Ziele", showsSeparator: false) { Chevron() }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            NavigationLink {
                DiagnosticsView(model: model)
            } label: {
                SettingsRow(label: "Diagnose", detail: "Probe, Voll-Download, Messprotokoll, Version") { Chevron() }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if model.phase != .idle && model.phase != .scanning {
                Button {
                    confirmDisconnect = true
                } label: {
                    SettingsRow(label: "Armband trennen", tint: Theme.coral) { EmptyView() }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(model.phase == .downloading)
            }
        }
    }
}

/// Hero card with the state of the connection and the one action that fits.
private struct ConnectionCard: View {
    let model: AppModel

    var body: some View {
        HeroCard(topic: .band, label: "Verbindung", value: title, badge: battery) {
            Text(detail)
                .font(.system(.caption, design: .rounded, weight: .bold))
                .opacity(0.75)
            actions
                .padding(.top, 4)
        }
    }

    private var title: String {
        switch model.phase {
        case .idle: "Nicht verbunden"
        case .scanning: "Suche läuft"
        case .connecting: model.autoSync ? "Wartet" : "Verbindet"
        case .preparing: "Koppeln"
        case .ready: "Verbunden"
        case .downloading: "Sync läuft"
        }
    }

    private var battery: String? {
        guard model.phase == .ready || model.phase == .downloading,
              let percent = model.report?.connection.batteryPercent else { return nil }
        return "Akku \(Int(percent.rounded())) %"
    }

    private var detail: String {
        if model.bluetooth != .poweredOn { return "Bluetooth: \(model.bluetooth.text)" }
        guard let last = model.lastCompletedSyncAt else { return model.statusText }
        var text = "Letzter Sync \(last.formatted(.relative(presentation: .named)))"
        // recentSyncs also holds aborted downloads; the count belongs to the completed one.
        let completed = model.recentSyncs.first { $0.endReason == .completed || $0.endReason == .idle }
        if let records = completed?.historicalRecords {
            text += " · \(DisplayFormat.count(records)) Datensätze"
        }
        return text
    }

    @ViewBuilder private var actions: some View {
        let bluetoothOn = model.bluetooth == .poweredOn
        switch model.phase {
        case .idle:
            if let band = model.rememberedBand {
                Button("Mit \(band.name) verbinden") { model.connectRemembered() }
                    .buttonStyle(CapsuleButtonStyle(kind: .onColor))
                    .disabled(!bluetoothOn)
                SecondaryHeroButton(title: "Anderes Armband suchen") { model.startScan() }
                    .disabled(!bluetoothOn)
            } else {
                Button("Armband suchen") { model.startScan() }
                    .buttonStyle(CapsuleButtonStyle(kind: .onColor))
                    .disabled(!bluetoothOn)
            }
        case .scanning:
            Button("Suche beenden") { model.stopScan() }
                .buttonStyle(CapsuleButtonStyle(kind: .onColor))
        case .connecting, .preparing:
            ProgressLine(text: model.statusText)
            SecondaryHeroButton(title: "Abbrechen") { model.disconnect() }
        case .ready:
            Button("Jetzt synchronisieren") { model.startDownload(.full) }
                .buttonStyle(CapsuleButtonStyle(kind: .onColor))
        case .downloading:
            ProgressLine(text: model.statusText)
            SecondaryHeroButton(title: "Abbrechen") { model.abortDownload() }
        }
    }
}

private struct ProgressLine: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            ProgressView().tint(Theme.onColor)
            Text(text)
                .font(.button)
        }
        .frame(maxWidth: .infinity, minHeight: 46)
        .background(Theme.onColor.opacity(0.12), in: Capsule())
    }
}

/// Text button on the hero card for the less likely action.
private struct SecondaryHeroButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .font(.button)
            .foregroundStyle(Theme.onColor)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
    }
}

private struct ScanCard: View {
    let model: AppModel

    var body: some View {
        Card(spacing: 0) {
            HStack(spacing: 10) {
                ProgressView().tint(Theme.secondary)
                Text("Suche … Armband in die Nähe halten")
                    .font(.label)
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.bottom, 6)
            ForEach(Array(model.discovered.enumerated()), id: \.element.id) { index, band in
                Button {
                    model.connect(to: band)
                } label: {
                    SettingsRow(label: band.name, showsSeparator: index > 0) {
                        Text(band.rssi.map { "\($0) dBm" } ?? "schon verbunden")
                            .font(.note)
                            .foregroundStyle(Theme.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            CardNote(text: "Beim ersten Verbinden fragt iOS nach dem Koppeln. Danach merkt sich die App das Armband.")
                .padding(.top, 8)
        }
    }
}

private struct RecentSyncsCard: View {
    let syncs: [DownloadSummary]

    var body: some View {
        Card(spacing: 0) {
            Text("Letzte Syncs")
                .font(.label)
                .foregroundStyle(Theme.secondary)
                .padding(.bottom, 6)
            ForEach(Array(syncs.enumerated()), id: \.offset) { index, sync in
                let finished = sync.endReason == .completed || sync.endReason == .idle
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(when(sync.startedAt))
                            .font(.rowValue)
                            .foregroundStyle(Theme.text)
                        Text(sync.trigger?.label ?? "–")
                            .font(.note)
                            .foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(DisplayFormat.count(sync.historicalRecords))
                            .font(.rowValue)
                            .foregroundStyle(Theme.text)
                        Text(finished ? DisplayFormat.duration(ms: sync.durationMs) : (sync.endReason?.label ?? "läuft"))
                            .font(.note)
                            .foregroundStyle(finished ? Theme.secondary : Theme.coral)
                    }
                }
                .frame(minHeight: 56)
                .overlay(alignment: .top) {
                    if index > 0 { Rectangle().fill(Theme.separator).frame(height: 1) }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func when(_ date: Date) -> String {
        Calendar.current.isDateInToday(date) ? DisplayFormat.time(date) : DisplayFormat.date(date)
    }
}

private struct DataCard: View {
    let model: AppModel

    var body: some View {
        Card {
            CardHeader(topic: .band, title: "Daten", pill: "nur auf diesem iPhone")
            if let error = model.storeError {
                Text(error)
                    .font(.note)
                    .foregroundStyle(Theme.rose)
            }
            ValueText(value: model.storedNotifications.map(DisplayFormat.count) ?? "–", unit: "Pakete gespeichert")
            exportState
            HStack(spacing: 10) {
                Button(exportTitle) { model.createExport() }
                    .buttonStyle(CapsuleButtonStyle(kind: .primary))
                    .disabled(model.storeError != nil || isExporting)
                Button(model.reportCopied ? "Kopiert" : "Messprotokoll") { model.copyReport() }
                    .buttonStyle(CapsuleButtonStyle(kind: .secondary))
            }
            CardNote(text: "Von iCloud-Backups ausgenommen. Den Export über „In Dateien sichern“ ablegen. „Messprotokoll“ kopiert den Bericht der Verbindung.")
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
                ProgressView().tint(Theme.secondary)
                Text("Export läuft … \(DisplayFormat.count(count)) Pakete")
                    .font(.note)
                    .foregroundStyle(Theme.secondary)
            }
        case let .ready(result, check):
            ShareLink(item: result.url) {
                Label("Datei teilen (\(DisplayFormat.bytes(result.compressedBytes)))", systemImage: "square.and.arrow.up")
                    .font(.button)
                    .foregroundStyle(Theme.sky)
            }
            Text(check.matches(result)
                 ? "Kontrolle: vollständig, \(check.notification) Pakete, \(check.session) Sitzungen"
                 : "Kontrolle: UNVOLLSTÄNDIG (\(check.notification) von \(result.notifications) Paketen, \(check.invalid) fehlerhafte Zeilen)")
                .font(.note)
                .foregroundStyle(check.matches(result) ? Theme.secondary : Theme.rose)
        case let .failed(message):
            Text(message)
                .font(.note)
                .foregroundStyle(Theme.rose)
        }
    }
}

struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(Theme.secondary)
            .accessibilityHidden(true)
    }
}
