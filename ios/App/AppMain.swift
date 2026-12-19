import BackgroundTasks
import SwiftUI
import UIKit

/// Creates the model at launch. When iOS relaunches the app in the background for a
/// Bluetooth event, no window appears, but the Bluetooth manager with its restore
/// identifier must exist right away; the background refresh must be registered before
/// launching ends.
final class AppDelegate: NSObject, UIApplicationDelegate {
    let model = AppModel()
    let profileStore = ProfileStore()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let model = self.model
        BGTaskScheduler.shared.register(forTaskWithIdentifier: AppModel.refreshTaskID, using: .main) { task in
            MainActor.assumeIsolated {
                guard let refresh = task as? BGAppRefreshTask else {
                    task.setTaskCompleted(success: false)
                    return
                }
                model.handleBackgroundRefresh(refresh)
            }
        }
        model.scheduleBackgroundRefresh()
        return true
    }
}

@main
struct FitnessTrackerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView(model: delegate.model, profileStore: delegate.profileStore)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                delegate.profileStore.reloadIfNeeded()
                delegate.model.appBecameActive()
            case .background: delegate.model.appEnteredBackground()
            default: break
            }
        }
    }
}
