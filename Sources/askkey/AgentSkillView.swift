import AskKeyCore
import SwiftUI

struct AgentSkillView: View {
    private let skill = AgentSkill(
        program: Bundle.main.executablePath ?? "",
        home: FileManager.default.homeDirectoryForCurrentUser.path)

    @State private var installations: [AgentSkill.Installation] = []
    @State private var failures: [AgentSkill.Destination: Error] = [:]

    var body: some View {
        Group {
            if let skill {
                content(for: skill)
            } else {
                Text("Please move askkey to the Applications folder to install agent skills.")
            }
        }
    }

    @ViewBuilder private func content(for skill: AgentSkill) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(installations, id: \.destination) { row($0, skill: skill) }
        }
        .onAppear { installations = skill.installations }
    }

    @ViewBuilder private func row(_ installation: AgentSkill.Installation, skill: AgentSkill) -> some View {
        let destination = installation.destination
        VStack(alignment: .leading, spacing: 2) {
            if installation.isDetected {
                Toggle(isOn: isInstalled(installation, skill: skill)) {
                    Text(verbatim: destination.agents)
                }
                .disabled(installation.state == .foreign)
            } else {
                LabeledContent {
                    Text("Not detected")
                } label: {
                    Text(verbatim: destination.agents)
                }
            }
            caption(Text(verbatim: "~/\(destination.skillsDirectory)"))
            if installation.state == .stale {
                caption(Text("Links to another copy of askkey"))
            } else if installation.state == .foreign {
                let path = (installation.path as NSString).abbreviatingWithTildeInPath
                caption(Text("\(path) already exists and is not changed."))
            }
            if let failure = failures[destination] {
                Text(failure.localizedDescription).foregroundStyle(.red)
            }
        }
    }

    private func isInstalled(_ installation: AgentSkill.Installation, skill: AgentSkill) -> Binding<Bool> {
        let destination = installation.destination
        return Binding {
            installation.state == .installed
        } set: { on in
            if on {
                install(skill, destination)
            } else {
                uninstall(skill, destination)
            }
            installations = skill.installations
        }
    }

    private func caption(_ text: Text) -> some View {
        text.font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
    }

    private func install(_ skill: AgentSkill, _ destination: AgentSkill.Destination) {
        failures[destination] = skill.install([destination])[destination]
    }

    private func uninstall(_ skill: AgentSkill, _ destination: AgentSkill.Destination) {
        do {
            try skill.uninstall(destination)
            failures[destination] = nil
        } catch {
            failures[destination] = error
        }
    }
}
