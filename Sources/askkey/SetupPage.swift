import AppKit
import AskKeyCore
import SwiftUI

struct SetupPage: View {
    let add: (() -> Void)?
    let message: String?

    @Environment(\.displayScale) private var displayScale
    @Environment(Updater.self) private var updater: Updater?

    var body: some View {
        VStack(spacing: 0) {
            header
            Form {
                if let message {
                    Section {
                        FailureLabel(message: message)
                    }
                }
                Section("Command Line Tool") {
                    CommandLineToolView()
                }
                Section("Agent Skill") {
                    AgentSkillView()
                }
                if let updater {
                    Section("Updates") {
                        AutomaticUpdatesToggle(updater: updater)
                    }
                }
            }
            .formStyle(.grouped)
        }
        .navigationTitle("Setup")
    }

    private static let iconSize: CGFloat = 64

    // The system renders the application icon at each size. SwiftUI resamples an image whose
    // representation does not match the displayed pixel size, so the header holds only the
    // representation that the system rendered for this size.
    private var icon: NSImage {
        let source = NSWorkspace.shared.icon(forFile: Bundle.app.bundlePath)
        let pixels = Int((SetupPage.iconSize * displayScale).rounded())
        guard let representation = source.representations
            .filter({ $0.pixelsWide >= pixels })
            .min(by: { $0.pixelsWide < $1.pixelsWide })
        else {
            return source
        }
        let icon = NSImage(size: NSSize(width: SetupPage.iconSize, height: SetupPage.iconSize))
        icon.addRepresentation(representation)
        return icon
    }

    private var header: some View {
        HStack(spacing: 16) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: SetupPage.iconSize, height: SetupPage.iconSize)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "askkey").font(.title2.bold())
                Text("Keychain secrets that scripts and agents cannot read until you approve.")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let add {
                Button("Add Secret", action: add)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(.leading, 20)
        .padding(.trailing, 20)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }
}
