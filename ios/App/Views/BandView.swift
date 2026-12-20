import BandKit
import SwiftUI

/// Sheet "Armband": connection, automatic sync, last syncs and the way to data, profile and
/// diagnosis. Everything here is real data from `AppModel`; the sub pages open in the stack
/// of the sheet.
struct BandView: View {
    let model: AppModel
    let profileStore: ProfileStore
    let onClose: () -> Void

    @State private var path: [BandPage] = []
    @State private var confirmDisconnect = false
    @Environment(\.palette) private var palette

    var body: some View {
        NavigationStack(path: $path) {
            PageScroll {
                SheetHeader(title: model.rememberedBand?.name ?? "WHOOP 4.0", onClose: onClose)
                connection
                autoSync
                actions
                if model.phase == .scanning {
                    ScanList(model: model)
                }
                if !model.recentSyncs.isEmpty {
                    SectionTitle("Letzte Syncs")
                    ForEach(Array(model.recentSyncs.prefix(5).enumerated()), id: \.offset) { index, sync in
                        SyncRow(sync: sync, showsRule: index > 0)
                    }
                }
                settings
                PageFooter(text: "Kein Server, keine Cloud. Alles bleibt auf dem Gerät.")
            }
            .navigationTitle("Armband")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: BandPage.self) { page in
                destination(page)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
            }
        }
        .confirmationDialog("Armband trennen?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
            Button("Trennen", role: .destructive) { model.disconnect() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Der automatische Sync wird dabei ausgeschaltet.")
        }
    }

    @ViewBuilder private func destination(_ page: BandPage) -> some View {
        switch page {
        case .export:
            DataExportView(model: model)
        case .profile:
            SettingsView(store: profileStore, onDone: {
                if !path.isEmpty { path.removeLast() }
            })
        case .diagnostics:
            DiagnosticsView(model: model)
        }
    }

    // MARK: Connection

    /// State in large serif, the Bluetooth notice, battery and last sync.
    @ViewBuilder private var connection: some View {
        SectionTitle("Verbindung")
        HStack(alignment: .center, spacing: 12) {
            Text(stateTitle)
                .serif(38)
            Spacer(minLength: 8)
            Image(systemName: "watch.analog")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(palette.muted)
                .accessibilityHidden(true)
        }
        if model.bluetooth != .poweredOn {
            Text("Bluetooth: \(model.bluetooth.text)")
                .font(.note)
                .foregroundStyle(palette.accent)
                .padding(.top, 8)
        }
        VStack(spacing: 0) {
            ListRow(label: "Akkustand", value: battery, showsRule: false)
            ListRow(label: "Letzter Sync", value: lastSync, detail: lastSyncRecords)
        }
        .padding(.top, 9)
    }

    private var stateTitle: String {
        switch model.phase {
        case .idle: "Nicht verbunden"
        case .scanning: "Suche läuft"
        case .connecting: model.autoSync ? "Wartet" : "Verbindet"
        case .preparing: "Koppeln"
        case .ready: "Verbunden"
        case .downloading: "Sync läuft"
        }
    }

    private var battery: String {
        guard model.phase == .ready || model.phase == .downloading,
              let percent = model.report?.connection.batteryPercent else { return "–" }
        return "\(Int(percent.rounded())) %"
    }

    private var lastSync: String {
        model.lastCompletedSyncAt.map { $0.formatted(.relative(presentation: .named)) } ?? "–"
    }

    /// Records of the last completed sync; recentSyncs also holds aborted downloads.
    private var lastSyncRecords: String? {
        guard model.lastCompletedSyncAt != nil else { return nil }
        let completed = model.recentSyncs.first { $0.endReason == .completed || $0.endReason == .idle }
        return completed.map { "\(DisplayFormat.count($0.historicalRecords)) Datensätze" }
    }

    private var autoSync: some View {
        VStack(alignment: .leading, spacing: 0) {
            SwitchRow(label: "Automatisch synchronisieren",
                      isOn: Binding(get: { model.autoSync }, set: { model.setAutoSync($0) }),
                      detail: "Lädt neue Daten, sobald das Armband in Reichweite ist, im Hintergrund höchstens alle 15 Minuten.")
                .disabled(model.rememberedBand == nil)
            Note("Die App nicht im App-Umschalter wegwischen, sonst weckt iOS sie nicht mehr. „Armband trennen“ schaltet den automatischen Sync aus.")
        }
    }

    // MARK: Actions

    /// The one action that fits the phase, plus the less likely one below it.
    private var actions: some View {
        VStack(spacing: 10) {
            let bluetoothOn = model.bluetooth == .poweredOn
            switch model.phase {
            case .idle:
                if let band = model.rememberedBand {
                    Button("Mit \(band.name) verbinden") { model.connectRemembered() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!bluetoothOn)
                    Button("Anderes Armband suchen") { model.startScan() }
                        .buttonStyle(PrimaryButtonStyle(prominent: false))
                        .disabled(!bluetoothOn)
                } else {
                    Button("Armband suchen") { model.startScan() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!bluetoothOn)
                }
            case .scanning:
                Button("Suche beenden") { model.stopScan() }
                    .buttonStyle(PrimaryButtonStyle())
            case .connecting, .preparing:
                ProgressLine(text: model.statusText)
                Button("Abbrechen") { model.disconnect() }
                    .buttonStyle(PrimaryButtonStyle(prominent: false))
            case .ready:
                Button("Jetzt synchronisieren") { model.startDownload(.full) }
                    .buttonStyle(PrimaryButtonStyle())
            case .downloading:
                ProgressLine(text: model.statusText)
                Button("Abbrechen") { model.abortDownload() }
                    .buttonStyle(PrimaryButtonStyle(prominent: false))
            }
        }
        .padding(.top, 18)
    }

    // MARK: Settings

    @ViewBuilder private var settings: some View {
        SectionTitle("Einstellungen")
        LinkRow(label: "Daten und Export", value: model.exportDue ? "Export empfohlen" : nil,
                valueColor: palette.accent, showsRule: false) {
            path.append(.export)
        }
        LinkRow(label: "Profil und Ziele") {
            path.append(.profile)
        }
        LinkRow(label: "Diagnose") {
            path.append(.diagnostics)
        }
        if model.phase != .idle && model.phase != .scanning {
            LinkRow(label: "Armband trennen", labelColor: palette.accent) {
                confirmDisconnect = true
            }
            .disabled(model.phase == .downloading)
        }
    }
}

/// Sub pages of the sheet.
private enum BandPage: Hashable {
    case export
    case profile
    case diagnostics
}

/// Spinner with the status while connecting or downloading.
private struct ProgressLine: View {
    let text: String

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(palette.muted)
            Text(text)
                .font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

/// Bands found while scanning; tapping one connects and remembers it.
private struct ScanList: View {
    let model: AppModel

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Gefundene Armbänder")
            HStack(spacing: 10) {
                ProgressView()
                    .tint(palette.muted)
                Text("Suche … Armband in die Nähe halten")
                    .font(.note)
                    .foregroundStyle(palette.muted)
            }
            .padding(.bottom, 6)
            ForEach(Array(model.discovered.enumerated()), id: \.element.id) { index, band in
                Button {
                    model.connect(to: band)
                } label: {
                    ListRow(label: band.name, showsRule: index > 0) {
                        Text(band.rssi.map { "\($0) dBm" } ?? "schon verbunden")
                            .font(.note)
                            .foregroundStyle(palette.muted)
                    }
                }
                .buttonStyle(.pressable)
            }
            Note("Beim ersten Verbinden fragt iOS nach dem Koppeln. Danach merkt sich die App das Armband.")
        }
    }
}

/// One of the last syncs: time and trigger, records and duration; aborted ones in the accent.
private struct SyncRow: View {
    let sync: DownloadSummary
    let showsRule: Bool

    @Environment(\.palette) private var palette

    var body: some View {
        let finished = sync.endReason == .completed || sync.endReason == .idle
        ListRow(label: when(sync.startedAt), detail: sync.trigger?.label ?? "–", showsRule: showsRule) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(DisplayFormat.count(sync.historicalRecords))
                Text(finished ? DisplayFormat.duration(ms: sync.durationMs) : (sync.endReason?.label ?? "läuft"))
                    .font(.note)
                    .foregroundStyle(finished ? palette.muted : palette.accent)
                    .multilineTextAlignment(.trailing)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func when(_ date: Date) -> String {
        Calendar.current.isDateInToday(date) ? DisplayFormat.time(date) : DisplayFormat.date(date)
    }
}
