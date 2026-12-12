import Darwin
import Foundation

public enum SecretInput {
    // A terminal in line mode silently drops input beyond MAX_CANON.
    static let terminalLimit = Int(MAX_CANON) - 1

    public static func read(for name: SecretName) throws -> Data {
        if isatty(STDIN_FILENO) == 0 {
            return try value(fromPipe: FileHandle.standardInput.readToEnd() ?? Data())
        }
        return try typedTwice(for: name, ask: prompt)
    }

    /// A passphrase prompt that never reads standard input, so a script cannot pipe one in.
    public static func exportPassphrase() throws -> Data {
        try exportPassphrase(read: prompt, isTerminal: { isatty(STDIN_FILENO) != 0 })
    }

    public static func exportPassphrase(
        read: (String) throws -> Data,
        isTerminal: () -> Bool
    ) throws -> Data {
        guard isTerminal() else {
            throw askkeyTerminal()
        }
        let first = try checked(try read("New export passphrase: "))
        guard try read("Type it again: ") == first else {
            throw AskKeyError(.invalidInput, localized: "the passphrases do not match. Nothing was written")
        }
        return first
    }

    public static func importPassphrase() throws -> Data {
        try importPassphrase(read: prompt, isTerminal: { isatty(STDIN_FILENO) != 0 })
    }

    public static func importPassphrase(
        read: (String) throws -> Data,
        isTerminal: () -> Bool
    ) throws -> Data {
        guard isTerminal() else {
            throw askkeyTerminal()
        }
        return try utf8(try read("Passphrase for the export file: "))
    }

    private static func askkeyTerminal() -> AskKeyError {
        AskKeyError(.approvalNotPossible, localized: "the passphrase needs a terminal. Run askkey in an interactive terminal")
    }

    private static func utf8(_ data: Data) throws -> Data {
        guard String(data: data, encoding: .utf8) != nil else {
            throw AskKeyError(.invalidInput, localized: "the passphrase is not valid UTF-8")
        }
        guard data.count <= EncryptedArchive.maximumPassphraseBytes else {
            throw AskKeyError(.invalidInput, localized: "the passphrase is longer than \(EncryptedArchive.maximumPassphraseBytes) bytes")
        }
        return data
    }

    private static func checked(_ data: Data) throws -> Data {
        let text = String(decoding: try utf8(data), as: UTF8.self)
        guard !text.isEmpty else {
            throw AskKeyError(.invalidInput, localized: "the passphrase is empty")
        }
        guard text.count >= 8 else {
            throw AskKeyError(.invalidInput, localized: "the passphrase must be at least 8 characters")
        }
        return data
    }

    static func typedTwice(for name: SecretName, ask: (String) throws -> Data) throws -> Data {
        let first = try value(fromTerminal: ask("Value for \(name): "))
        guard try ask("Type it again: ") == first else {
            throw AskKeyError(.invalidInput, localized: "the values do not match. Nothing was stored")
        }
        return first
    }

    static func value(fromPipe data: Data) throws -> Data {
        try nonEmpty(data.last == UInt8(ascii: "\n") ? data.dropLast() : data)
    }

    static func value(fromTerminal data: Data) throws -> Data {
        guard data.count < terminalLimit else {
            throw AskKeyError(.invalidInput, localized: "the value is too long to type. Give it on standard input")
        }
        return try nonEmpty(data)
    }

    private static func nonEmpty(_ data: Data) throws -> Data {
        guard !data.isEmpty else {
            throw AskKeyError(.invalidInput, localized: "the value is empty")
        }
        return Data(data)
    }

    private static func prompt(_ text: String) throws -> Data {
        var buffer = [CChar](repeating: 0, count: terminalLimit + 2)
        defer { buffer.withUnsafeMutableBytes { _ = memset_s($0.baseAddress, $0.count, 0, $0.count) } }
        guard readpassphrase(text, &buffer, buffer.count, RPP_REQUIRE_TTY) != nil else {
            throw AskKeyError(.other, localized: "cannot read from the terminal")
        }
        return try typedLimit(buffer.withUnsafeBytes { Data($0.prefix { $0 != 0 }) })
    }

    /// The tty and this buffer both cut long lines, and a cut would silently turn a typed
    /// secret into a different one; anything at or past the limit is refused instead.
    static func typedLimit(_ data: Data) throws -> Data {
        guard data.count < Self.terminalLimit else {
            throw AskKeyError(.invalidInput, localized: "the input is too long to type; give it on standard input")
        }
        return data
    }
}
