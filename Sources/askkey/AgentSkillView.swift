import AskKeyCore
import SwiftUI

struct AgentSkillView: View {
    private let skill = AgentSkill(
        program: Bundle.main.executablePath ?? "",
        home: FileManager.default.homeDirectoryForCurrentUser.path)

    @State private var installations: [AgentSkill.Installation] = []
    @State private var selection: Set<AgentSkill.Destination> = []
    @State private var failures: [String] = []

    var body: some View {
        WindowSection(title: "Agent Skill") {
            if let skill {
                content(for: skill)
            } else {
                Text("Please move askkey to the Applications folder to install agent skills.")
            }
        }
    }

    @ViewBuilder private func content(for skill: AgentSkill) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(installations, id: \.destination) { row($0) }
        }
        .onAppear { installations = skill.installations }
        if installations.contains(where: \.isInstallable) {
            Button("Install Agent Skill") { install(skill) }
                .disabled(selection.isEmpty)
        }
        ForEach(failures, id: \.self) { Text($0).foregroundStyle(.red) }
    }

    @ViewBuilder private func row(_ installation: AgentSkill.Installation) -> some View {
        let destination = installation.destination
        VStack(alignment: .leading, spacing: 2) {
            if installation.state == .installed {
                Label {
                    Text(verbatim: destination.agents)
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
                .accessibilityValue(Text("Installed"))
            } else {
                Toggle(isOn: isSelected(destination)) { Text(verbatim: destination.agents) }
                    .disabled(!installation.isInstallable)
            }
            if installation.state == .stale {
                caption(Text("Links to another copy of askkey"))
            } else if installation.state == .foreign {
                let path = (installation.path as NSString).abbreviatingWithTildeInPath
                caption(Text("\(path) already exists and is not changed."))
            }
        }
    }

    private func isSelected(_ destination: AgentSkill.Destination) -> Binding<Bool> {
        Binding {
            selection.contains(destination)
        } set: { selected in
            if selected {
                selection.insert(destination)
            } else {
                selection.remove(destination)
            }
        }
    }

    private func caption(_ text: Text) -> some View {
        text.font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
    }

    private func install(_ skill: AgentSkill) {
        failures = skill.install(selection)
            .map { "\($0.key.agents): \($0.value.localizedDescription)" }
            .sorted()
        selection = []
        installations = skill.installations
    }
}
