import Foundation

public struct ExecRequest {
    public struct Variable: Equatable {
        public let variable: String
        public let secret: SecretName
    }

    public let variables: [Variable]
    public let program: String
    public let arguments: [String]
    private let command: String

    public var access: Access {
        var seen: Set<SecretName> = []
        let names = variables.map(\.secret).filter { seen.insert($0).inserted }
        return .exec(names, program: program, arguments: arguments)
    }

    public init(env: [String], command: [String], searchPath: String, directory: String) throws {
        guard !env.isEmpty else {
            throw AskKeyError(.invalidInput, "give at least one --env VAR=NAME")
        }
        guard let first = command.first else {
            throw AskKeyError(.invalidInput, "give a command after '--'")
        }
        var variables: [Variable] = []
        for assignment in env {
            let variable = try Self.parse(assignment)
            guard !variables.contains(where: { $0.variable == variable.variable }) else {
                throw AskKeyError(.invalidInput, "\(variable.variable) is given twice")
            }
            variables.append(variable)
        }
        self.variables = variables
        self.command = first
        arguments = Array(command.dropFirst())
        program = try Self.resolve(first, searchPath: searchPath, directory: directory)
    }

    public var argumentVector: [String] { [command] + arguments }

    public func environment(
        from inherited: [String: String], values: [SecretName: Data]
    ) throws -> [Data] {
        var environment = inherited.filter { !$0.key.hasPrefix("DYLD_") }.mapValues { Data($0.utf8) }
        for assignment in variables {
            guard let value = values[assignment.secret], !value.contains(0) else {
                throw AskKeyError(
                    .invalidInput, "'\(assignment.secret)' cannot be put in an environment variable")
            }
            environment[assignment.variable] = value
        }
        return environment.map { Data("\($0.key)=".utf8) + $0.value }
    }

    private static func parse(_ assignment: String) throws -> Variable {
        let parts = assignment.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else {
            throw AskKeyError(.invalidInput, "--env needs the form VAR=NAME")
        }
        let variable = String(parts[0])
        guard variable.wholeMatch(of: /[A-Za-z_][A-Za-z0-9_]*/) != nil else {
            throw AskKeyError(.invalidInput, "VAR in --env must match [A-Za-z_][A-Za-z0-9_]*")
        }
        guard !variable.hasPrefix("DYLD_") else {
            throw AskKeyError(.invalidInput, "DYLD_ variables are not allowed")
        }
        return Variable(variable: variable, secret: try SecretName(String(parts[1])))
    }

    private static func resolve(_ command: String, searchPath: String, directory: String) throws -> String {
        func absolute(_ path: String) -> String {
            path.hasPrefix("/") ? path : (directory as NSString).appendingPathComponent(path)
        }
        let candidates =
            command.contains("/")
            ? [absolute(command)]
            : searchPath.split(separator: ":").map { absolute("\($0)/\(command)") }
        let found = candidates.first { path in
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
                && !isDirectory.boolValue && FileManager.default.isExecutableFile(atPath: path)
        }
        guard !command.isEmpty, let found else {
            throw AskKeyError(.invalidInput, "'\(command)' is not an executable program")
        }
        return try physical(found)
    }

    private static func physical(_ path: String) throws -> String {
        let components = path.split(separator: "/")
        guard components.contains(".") || components.contains("..") else {
            return path
        }
        guard let resolved = realpath(path, nil) else {
            throw AskKeyError(.invalidInput, "cannot resolve '\(path)'")
        }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}
