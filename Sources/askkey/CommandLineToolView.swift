import AskKeyCore
import SwiftUI

struct CommandLineToolView: View {
    @State private var tool: CommandLineTool
    @State private var failure: String?

    init() {
        _tool = State(initialValue: CommandLineTool(
            program: Self.commandLineProgram,
            home: FileManager.default.homeDirectoryForCurrentUser.path))
    }

    private static var commandLineProgram: String {
        Bundle.main.bundleURL.appending(path: "Contents/MacOS/askkey").path(percentEncoded: false)
    }

    var body: some View {
        Group {
            content(for: tool)
            if let failure {
                Text(failure).foregroundStyle(.red)
            }
        }
    }

    @ViewBuilder private func content(for tool: CommandLineTool) -> some View {
        let installed = tool.links.filter(\.isInstalled).map(\.name)
        let homebrewFolders = Set(tool.links.compactMap(\.homebrewDirectory)).sorted()
        let reliesOnLocalBin = tool.links.contains {
            $0.state == .installed && $0.homebrewDirectory == nil
        }
        let foreign = tool.links.filter { $0.state == .foreign }.map(\.name)
        if !installed.isEmpty && tool.installable.isEmpty {
            Label {
                Text("Installed")
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
            caption(Text("Type \(installed.formatted(.list(type: .or))) in a terminal."))
            if !homebrewFolders.isEmpty {
                caption(Text("Installed by Homebrew in \(homebrewFolders.formatted(.list(type: .and)))"))
            }
            if reliesOnLocalBin {
                caption(Text("Make sure ~/.local/bin is on your PATH."))
            }
            Text("This app does not need to be open for askkey to work.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
        } else if let obstacle = tool.obstacle {
            switch obstacle {
            case .appNotInApplications:
                Text("To install the Command Line Tool, move askkey to the Applications folder and open it again.")
            }
        } else if !tool.installable.isEmpty {
            Button("Install Command Line Tool") { install() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            let names = tool.installable.map(\.name).formatted(.list(type: .and))
            let folder = (tool.directory as NSString).abbreviatingWithTildeInPath
            caption(Text("Adds \(names) to \(folder)."))
            caption(Text("Make sure ~/.local/bin is on your PATH."))
        }
        ForEach(foreign, id: \.self) { name in
            caption(Text("\(name) is used by another program and is not changed."))
        }
    }

    private func caption(_ text: Text) -> some View {
        text.font(.callout).foregroundStyle(.secondary)
    }

    private func install() {
        failure = nil
        let program = Self.commandLineProgram
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let tool = CommandLineTool(program: program, home: home)
        do {
            try tool.install()
        } catch {
            failure = error.localizedDescription
        }
        self.tool = CommandLineTool(program: program, home: home)
    }
}
