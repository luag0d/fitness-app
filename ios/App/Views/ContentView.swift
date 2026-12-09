import SwiftUI

/// Placeholder screen for step 1: proves that build, signing via SideStore and
/// launch work. Bluetooth and sync follow in the next steps.
struct ContentView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Installierter Stand") {
                    LabeledContent("Version", value: AppInfo.version)
                    LabeledContent("Build", value: AppInfo.build)
                    LabeledContent("Commit", value: AppInfo.commit)
                }
                Section {
                    Text("Bluetooth und Sync folgen in den nächsten Schritten.")
                        .foregroundStyle(.secondary)
                } footer: {
                    Text("Eigene Näherungen, kein Medizinprodukt. Alle Daten bleiben auf diesem iPhone.")
                }
            }
            .navigationTitle("Fitness Tracker")
        }
    }
}

#Preview {
    ContentView()
}
