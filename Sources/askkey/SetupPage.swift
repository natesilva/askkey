import AppKit
import SwiftUI

struct SetupPage: View {
    let add: (() -> Void)?
    let message: String?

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
            }
            .formStyle(.grouped)
        }
        .navigationTitle("Setup")
    }

    private var header: some View {
        HStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "askkey").font(.title2.bold())
                Text("Keychain secrets that are released only when you approve.")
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
