import AppKit
import AskKeyCore
import SwiftUI

struct AskKeyApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    private let model: SecretsModel?
    private let failure: String?

    init() {
        do {
            let model = SecretsModel(store: try openStore(), pasteboard: SecretsModel.copyToPasteboard)
            model.load()
            self.model = model
            failure = nil
        } catch {
            self.model = nil
            failure = (error as? AskKeyError)?.message ?? error.localizedDescription
        }
    }

    var body: some Scene {
        Window("askkey", id: "main") {
            if let model {
                SecretsSplitView(model: model)
            } else {
                ContentUnavailableView(
                    "askkey cannot reach its keychain",
                    systemImage: "exclamationmark.triangle",
                    description: Text(failure ?? ""))
            }
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1000, height: 620)
        .defaultPosition(UnitPoint(x: 0.5, y: 1.0 / 3))
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About askkey") { About.show() }
            }
            CommandGroup(replacing: .newItem) {
                Button("New Secret") { model?.isAdding = true }
                    .keyboardShortcut("n")
                    .disabled(model == nil)
            }
            CommandGroup(after: .textEditing) {
                Button("Find") { model?.findRequested = true }
                    .keyboardShortcut("f")
                    .disabled(model == nil)
            }
        }
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
