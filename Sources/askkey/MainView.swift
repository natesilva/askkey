import AppKit
import SwiftUI

struct MainView: View {
    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 112, height: 112)
                    .accessibilityHidden(true)
                Text(verbatim: "askkey").font(.largeTitle.bold())
                Text("Keychain secrets that are released only when you approve.")
                    .foregroundStyle(.secondary)
            }
            Divider()
            CommandLineToolView()
            Divider()
            AgentSkillView()
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(32)
        .frame(width: 460)
    }
}
