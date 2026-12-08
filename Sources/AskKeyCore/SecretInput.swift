import Darwin
import Foundation

public enum SecretInput {
    // A terminal in line mode silently drops input beyond MAX_CANON.
    private static let terminalLimit = Int(MAX_CANON) - 1

    public static func read(for name: SecretName) throws -> Data {
        if isatty(STDIN_FILENO) == 0 {
            return try value(fromPipe: FileHandle.standardInput.readToEnd() ?? Data())
        }
        return try typedTwice(for: name, ask: prompt)
    }

    static func typedTwice(for name: SecretName, ask: (String) throws -> Data) throws -> Data {
        let first = try value(fromTerminal: ask("Value for \(name): "))
        guard try ask("Type it again: ") == first else {
            throw AskKeyError(.invalidInput, "the values do not match. Nothing was stored")
        }
        return first
    }

    static func value(fromPipe data: Data) throws -> Data {
        try nonEmpty(data.last == UInt8(ascii: "\n") ? data.dropLast() : data)
    }

    static func value(fromTerminal data: Data) throws -> Data {
        guard data.count < terminalLimit else {
            throw AskKeyError(.invalidInput, "the value is too long to type. Give it on standard input")
        }
        return try nonEmpty(data)
    }

    private static func nonEmpty(_ data: Data) throws -> Data {
        guard !data.isEmpty else {
            throw AskKeyError(.invalidInput, "the value is empty")
        }
        return Data(data)
    }

    private static func prompt(_ text: String) throws -> Data {
        var buffer = [CChar](repeating: 0, count: terminalLimit + 2)
        defer { buffer.withUnsafeMutableBytes { _ = memset_s($0.baseAddress, $0.count, 0, $0.count) } }
        guard readpassphrase(text, &buffer, buffer.count, RPP_REQUIRE_TTY) != nil else {
            throw AskKeyError(.other, "cannot read from the terminal")
        }
        return buffer.withUnsafeBytes { Data($0.prefix { $0 != 0 }) }
    }
}
