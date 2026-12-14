import Foundation

public struct RunRequest {
    public let variables: [SecretName]
    public let program: String
    public let executable: String
    public let arguments: [String]
    private let command: String

    public var access: Access {
        var seen: Set<SecretName> = []
        let names = variables.filter { seen.insert($0).inserted }
        return .run(names, program: executable, target: program == executable ? nil : program, arguments: arguments)
    }

    public func validateBeforeRun() throws {
        guard try Self.physical(executable) == program else {
            throw AskKeyError(.other, localized: "the program changed after the approval. Run askkey again")
        }
    }

    public init(env: [String], command: [String], searchPath: String, directory: String) throws {
        guard !env.isEmpty else {
            throw AskKeyError(.invalidInput, localized: "give at least one --env NAME")
        }
        guard let first = command.first else {
            throw AskKeyError(.invalidInput, localized: "give a command after '--'")
        }
        variables = try env.map(Self.parse)
        self.command = first
        arguments = Array(command.dropFirst())
        executable = try Self.find(first, searchPath: searchPath, directory: directory)
        program = try Self.physical(executable)
    }

    public var argumentVector: [String] { [command] + arguments }

    public func environment(
        from inherited: [String: String], values: [SecretName: Data]
    ) throws -> [Data] {
        var environment = inherited.filter { !$0.key.hasPrefix("DYLD_") }.mapValues { Data($0.utf8) }
        for name in variables {
            guard let value = values[name], !value.contains(0) else {
                throw AskKeyError(.invalidInput, localized: "'\(name.description)' cannot be put in an environment variable")
            }
            environment[name.description] = value
        }
        return environment.map { Data("\($0.key)=".utf8) + $0.value }
    }

    private static func parse(_ name: String) throws -> SecretName {
        guard !name.hasPrefix("DYLD_") else {
            throw AskKeyError(.invalidInput, localized: "DYLD_ variables are not allowed")
        }
        return try SecretName(name)
    }

    private static func find(_ command: String, searchPath: String, directory: String) throws -> String {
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
            throw AskKeyError(.invalidInput, localized: "'\(command)' is not an executable program")
        }
        return URL(filePath: found).standardized.path(percentEncoded: false)
    }

    private static func physical(_ path: String) throws -> String {
        guard let resolved = realpath(path, nil) else {
            throw AskKeyError(.invalidInput, localized: "cannot resolve '\(path)'")
        }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}
