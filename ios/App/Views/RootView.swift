import Combine
import SwiftUI

enum AppTab: CaseIterable {
    case today
    case sleep
    case trends
    case band

    var title: String {
        switch self {
        case .today: "Heute"
        case .sleep: "Schlaf"
        case .trends: "Verlauf"
        case .band: "Armband"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .sleep: "moon"
        case .trends: "chart.xyaxis.line"
        case .band: "antenna.radiowaves.left.and.right"
        }
    }
}

/// Four screens with a floating tab bar; the settings open as a sheet from "Heute" and
/// "Armband".
struct RootView: View {
    let model: AppModel
    let profileStore: ProfileStore

    @State private var tab: AppTab = .today
    @State private var showSettings = false
    /// The screens read the date while drawing; a new day redraws them.
    @State private var day = Calendar.current.startOfDay(for: Date())
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch tab {
            case .today:
                TodayView(profile: profileStore.profile, heart: model.heartToday,
                          derivingHeart: model.derivingHeartRates,
                          onOpenSleep: { tab = .sleep },
                          onOpenSettings: { showSettings = true })
            case .sleep:
                SleepView(profile: profileStore.profile)
            case .trends:
                TrendsView(profile: profileStore.profile)
            case .band:
                BandView(model: model, onOpenSettings: { showSettings = true })
            }
        }
        .id(day)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.ignoresSafeArea())
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            updateDay()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { updateDay() }
        }
        .safeAreaInset(edge: .bottom) {
            TabBar(selection: $tab)
                .padding(.horizontal, 14)
                .padding(.bottom, 4)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(store: profileStore) { showSettings = false }
                .presentationBackground(Theme.background)
                .preferredColorScheme(.dark)
        }
        .preferredColorScheme(.dark)
        .tint(Theme.mint)
    }

    private func updateDay() {
        let today = Calendar.current.startOfDay(for: Date())
        if today != day {
            day = today
            model.refreshEvaluation()
        }
    }
}

private struct TabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let selected = tab == selection
                Button {
                    selection = tab
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 19, weight: .semibold))
                        if selected {
                            Text(tab.title)
                                .font(.button)
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(selected ? Theme.onColor : Theme.secondary)
                    .padding(.horizontal, selected ? 18 : 0)
                    .frame(minWidth: 56, minHeight: 50)
                    .background(selected ? Theme.text : Color.clear, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
                if tab != AppTab.allCases.last { Spacer(minLength: 0) }
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 66)
        .background(Theme.tabBar, in: Capsule())
        .overlay(Capsule().stroke(Theme.separator, lineWidth: 1))
        .animation(.snappy(duration: 0.25), value: selection)
    }
}
