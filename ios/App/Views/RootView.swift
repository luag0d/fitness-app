import Combine
import SwiftUI

/// The four pages with the flat tab bar at the bottom. Band, profile and the details of
/// recovery and strain open as light sheets; values jump to other pages via `Navigator`.
struct RootView: View {
    let model: AppModel
    let profileStore: ProfileStore

    @State private var tab: AppTab = .overview
    /// The metric shown large on Analyse.
    @State private var metric: Metric = .hrv
    /// Section of Tag to scroll to; TodayView sets it back to nil.
    @State private var anchor: DayAnchor?
    @State private var activeSheet: AppSheet?
    /// The pages read the date while drawing; a new day redraws them.
    @State private var day = Calendar.current.startOfDay(for: Date())
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let profile = profileStore.profile
        let navigator = self.navigator
        Group {
            switch tab {
            case .overview:
                OverviewView(model: model, profile: profile, navigator: navigator)
            case .day:
                TodayView(model: model, profile: profile, anchor: $anchor, navigator: navigator)
            case .night:
                SleepView(model: model, profile: profile, navigator: navigator)
            case .analysis:
                TrendsView(model: model, profile: profile, selected: $metric, navigator: navigator)
            }
        }
        .id(day)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .top, spacing: 0) {
            // Fixed band behind the status bar in the colour of the page's top edge, so the
            // page does not scroll under the clock (as in the layout).
            Color.clear
                .frame(height: 0)
                .background(tab.statusBackground)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TabBar(selection: tab) { navigator.open($0) }
        }
        .background(tab.palette.background)
        .environment(\.palette, tab.palette)
        // All colours are explicit and made for dark ground; system controls on the pages
        // stay dark even while the window is light on Tag.
        .environment(\.colorScheme, .dark)
        .tint(tab.palette.accent)
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            updateDay()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { updateDay() }
        }
        .sheet(item: $activeSheet) { sheet in
            sheetContent(sheet, navigator: navigator)
                .sheetStyle()
        }
        // The status bar follows the colour scheme of the window: dark text on the light top
        // edge of Tag, light text on the other pages. Still to be checked on the iPhone.
        .preferredColorScheme(tab == .day ? .light : .dark)
    }

    /// Jumps for the pages and sheets. Every jump to a page closes an open sheet first.
    private var navigator: Navigator {
        Navigator(
            open: { target in
                activeSheet = nil
                tab = target
            },
            openDay: { target in
                activeSheet = nil
                anchor = target
                tab = .day
            },
            select: { target in
                activeSheet = nil
                metric = target
                tab = .analysis
            },
            show: { sheet in
                activeSheet = sheet
            }
        )
    }

    @ViewBuilder
    private func sheetContent(_ sheet: AppSheet, navigator: Navigator) -> some View {
        switch sheet {
        case .band:
            BandView(model: model, profileStore: profileStore, onClose: { activeSheet = nil })
        case .profile:
            // The stack only carries the keyboard toolbar of the number fields; the sheet has
            // its own header, so the bar stays hidden.
            NavigationStack {
                SettingsView(store: profileStore, onDone: { activeSheet = nil })
                    .toolbar(.hidden, for: .navigationBar)
            }
        case .recovery:
            RecoverySheet(navigator: navigator, onClose: { activeSheet = nil })
        case .strain:
            StrainSheet(navigator: navigator, onClose: { activeSheet = nil })
        }
    }

    private func updateDay() {
        let today = Calendar.current.startOfDay(for: Date())
        if today != day {
            day = today
            model.refreshEvaluation()
        }
    }
}

/// Flat tab bar (nav, .tab): symbol above the title, the active tab in the accent of the page.
private struct TabBar: View {
    let selection: AppTab
    let onSelect: (AppTab) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let selected = tab == selection
                Button {
                    onSelect(tab)
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: tab == .overview ? 19 : 21))
                            .frame(height: 24)
                        Text(tab.title)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? palette.accent : palette.muted)
                    .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 65)
        .overlay(alignment: .top) { Hairline() }
        .background(palette.background)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
