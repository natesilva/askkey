import SwiftUI

struct CheckForUpdatesButton: View {
    let updater: Updater

    var body: some View {
        Button("Check for Updates…") { updater.checkForUpdates() }
            .disabled(!updater.canCheckForUpdates)
    }
}

struct AutomaticUpdatesToggle: View {
    @Bindable var updater: Updater

    var body: some View {
        Toggle("Check for updates automatically", isOn: $updater.automaticallyChecksForUpdates)
        Text("Checks once a day while this window is open.")
            .font(.callout)
            .foregroundStyle(.secondary)
    }
}
