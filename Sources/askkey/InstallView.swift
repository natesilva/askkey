import AskKeyCore
import SwiftUI

struct InstallView: View {
    @State private var tool: CommandLineTool?
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Command Line Tool").font(.headline)
            if let tool {
                status(of: tool)
            } else {
                ProgressView("Reading your shell's PATH…")
            }
            if let failure {
                Text(failure).foregroundStyle(.red)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
        .frame(width: 440, alignment: .leading)
        .task { await refresh() }
    }

    @ViewBuilder private func status(of tool: CommandLineTool) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
            ForEach(tool.links, id: \.name) { link in
                GridRow {
                    Text((link.path as NSString).abbreviatingWithTildeInPath).font(.body.monospaced())
                    Text(description(of: link.state)).foregroundStyle(.secondary)
                }
            }
        }
        switch tool.obstacle {
        case .appNotInApplications:
            Text("To install, move askkey.app to the Applications folder and open it again.")
        case .administratorNeedsSystemApplications:
            Text("Your PATH has no ~/.local/bin or ~/bin. To install in /usr/local/bin, move askkey.app to /Applications and open it again.")
        case nil:
            if tool.needsAdministrator && !tool.installable.isEmpty {
                Text("Your PATH has no ~/.local/bin or ~/bin, so macOS will ask for an administrator password.")
            }
        }
        Button("Install Command Line Tool") { install(tool) }
            .disabled(tool.installable.isEmpty)
    }

    private func description(of state: CommandLineTool.LinkState) -> String {
        switch state {
        case .missing: String(localized: "not installed")
        case .installed: String(localized: "installed")
        case .stale: String(localized: "points to another copy of askkey")
        case .foreign: String(localized: "used by another program, not changed")
        }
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
