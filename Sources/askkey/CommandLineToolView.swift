import AskKeyCore
import SwiftUI

struct CommandLineToolView: View {
    @State private var tool: CommandLineTool?
    @State private var failure: String?

    var body: some View {
        VStack(spacing: 10) {
            if let tool {
                content(for: tool)
            } else {
                ProgressView("Reading your shell's PATH…")
            }
            if let failure {
                Text(failure).foregroundStyle(.red)
            }
        }
        .task { await refresh() }
    }

    @ViewBuilder private func content(for tool: CommandLineTool) -> some View {
        let installed = tool.links.filter { $0.state == .installed }.map(\.name)
        let foreign = tool.links.filter { $0.state == .foreign }.map(\.name)
        if !installed.isEmpty && installed.count + foreign.count == tool.links.count {
            Label {
                Text("Command Line Tool installed")
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
            .font(.headline)
            caption(Text("Type \(installed.formatted(.list(type: .or))) in a terminal."))
            Text("This app does not need to be open for askkey to work.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
        } else if let obstacle = tool.obstacle {
            switch obstacle {
            case .appNotInApplications:
                Text("To install the Command Line Tool, move askkey.app to the Applications folder and open it again.")
            case .administratorNeedsSystemApplications:
                Text("Your PATH has no ~/.local/bin or ~/bin. To install in /usr/local/bin, move askkey.app to /Applications and open it again.")
            }
        } else if !tool.installable.isEmpty {
            Button("Install Command Line Tool") { install(tool) }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            let names = tool.installable.map(\.name).formatted(.list(type: .and))
            let folder = (tool.directory as NSString).abbreviatingWithTildeInPath
            caption(Text("Adds \(names) to \(folder)."))
            if tool.needsAdministrator {
                caption(Text("macOS will ask for an administrator password."))
            }
        }
        ForEach(foreign, id: \.self) { name in
            caption(Text("\(name) is used by another program and is not changed."))
        }
    }

    private func caption(_ text: Text) -> some View {
        text.font(.callout).foregroundStyle(.secondary)
    }

    private func refresh() async {
        let searchPath = await Task.detached { LoginShell.searchPath() }.value
        tool = CommandLineTool(
            program: Bundle.main.executablePath ?? "",
            home: FileManager.default.homeDirectoryForCurrentUser.path,
            searchPath: searchPath)
    }

    private func install(_ tool: CommandLineTool) {
        failure = nil
        do {
            if tool.needsAdministrator {
                try runAsAdministrator(tool.administratorCommand)
            } else {
                try tool.installInUserDirectory()
            }
        } catch {
            failure = error.localizedDescription
        }
        Task { await refresh() }
    }

    private func runAsAdministrator(_ command: String) throws {
        let cancelled = -128
        var error: NSDictionary?
        NSAppleScript(source: "do shell script \"\(command)\" with administrator privileges")?
            .executeAndReturnError(&error)
        guard let error, error[NSAppleScript.errorNumber] as? Int != cancelled else { return }
        let message = error[NSAppleScript.errorMessage] as? String ?? String(localized: "installation failed")
        throw NSError(domain: "askkey", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
