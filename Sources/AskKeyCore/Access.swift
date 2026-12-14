import Foundation

public enum Access: Sendable {
    case get(SecretName)
    case run([SecretName], program: String, target: String?, arguments: [String])
    case replace(SecretName)
    case delete(SecretName)
    case show(SecretName)
    case export([SecretName], file: String)
    case restore([SecretName], replaces: [SecretName], file: String)

    // The system cuts the reason of an approval dialog at 512 characters without a mark.
    static let reasonLimit = 500

    var names: [SecretName] {
        switch self {
        case .get(let name), .replace(let name), .delete(let name), .show(let name): [name]
        case .run(let names, _, _, _), .export(let names, _), .restore(let names, _, _): names
        }
    }

    // The system puts "<app> is trying to " before the reason and a period after it.
    // Each reason ends with a sentence, so that the period does not follow a name or an argument.
    func reason(in bundle: Bundle = .app) throws -> String {
        func text(_ key: StaticString, _ english: String.LocalizationValue) -> String {
            String(localized: key, defaultValue: english, bundle: bundle)
        }
        switch self {
        case .get(let name):
            return try fitting(
                text("dialog.get", "read this secret:\n\n\(name.description)\n\nThe calling program receives the value"))
        case .replace(let name):
            return try fitting(
                text("dialog.replace", "replace this secret:\n\n\(name.description)\n\nThe old value is lost"))
        case .delete(let name):
            return try fitting(
                text("dialog.delete", "delete this secret:\n\n\(name.description)\n\nYou cannot undo this"))
        case .show(let name):
            return try fitting(
                text(
                    "dialog.show",
                    "show this secret:\n\n\(name.description)\n\nThe value appears in the askkey window or on the clipboard"))
        case .run(let names, let program, let target, let arguments):
            let list = names.map(\.description).joined(separator: "\n")
            let path = Self.shown(program)
                + (target.map { " -> " + Self.shown($0) } ?? "")
            let one = names.count == 1
            let head =
                one
                ? text("dialog.run.one", "run a program with this secret:\n\n\(list)\n\nProgram: \(path)")
                : text("dialog.run.many", "run a program with these secrets:\n\n\(list)\n\nProgram: \(path)")
            let end =
                one
                ? text("dialog.run.end.one", "\n\nThe program receives the value")
                : text("dialog.run.end.many", "\n\nThe program receives the values")
            guard !arguments.isEmpty else {
                return try fitting(head + end)
            }
            return try shortening(
                head + text("dialog.run.arguments", "\nArguments: "),
                arguments.map(Self.shown).joined(separator: " "), end
            ) { text("dialog.run.omitted", " [\($0) more characters not shown]") }
        case .export(_, let file):
            let path = Self.shown(file)
            return try fitting(
                names.count == 1
                ? text(
                    "dialog.export.one",
                    "export this secret to a file:\n\nThe file \(path) will hold its value under your passphrase")
                : text(
                    "dialog.export.many",
                    "export all \(names.count) secrets to a file:\n\nThe file \(path) will hold their values under your passphrase"))
        case .restore(let all, let replaces, let file):
            return try restoreReason(count: all.count, replaces: replaces, file: file, in: bundle)
        }
    }

    // The restore dialog states the count, names only the secrets it replaces so that the
    // destructive part stays named, and trims that list under the dialog limit.
    private func restoreReason(count: Int, replaces: [SecretName], file: String, in bundle: Bundle) throws -> String {
        func text(_ key: StaticString, _ english: String.LocalizationValue) -> String {
            String(localized: key, defaultValue: english, bundle: bundle)
        }
        let path = Self.shown(file)
        if count == 1, let name = names.first {
            return try fitting(
                replaces.contains(name)
                ? text(
                    "dialog.restore.one.replace",
                    "restore this secret from a file:\n\n\(name.description)\n\nThe file \(path) holds its replacement; the old value is lost")
                : text(
                    "dialog.restore.one.add",
                    "restore this secret from a file:\n\n\(name.description)\n\nThe file \(path) holds it under a name this Mac does not store yet"))
        }
        guard !replaces.isEmpty else {
            return try fitting(
                text(
                    "dialog.restore.many.add",
                    "restore \(count) secrets from a file:\n\nThe file \(path) holds them; every name is new on this Mac"))
        }
        let none = ""
        let empty = text(
            "dialog.restore.many.replace",
            "restore \(count) secrets from a file:\n\nThe file \(path) holds them; \(replaces.count) of them replace stored secrets:\n\n\(none)\n\nThe old values are lost")
        let list = try bounded(replaces, budget: Self.reasonLimit - empty.count)
        return try fitting(
            text(
                "dialog.restore.many.replace",
                "restore \(count) secrets from a file:\n\nThe file \(path) holds them; \(replaces.count) of them replace stored secrets:\n\n\(list)\n\nThe old values are lost"))
    }

    // Lists whole names while they fit, then one line that counts the rest. The text grows
    // strictly with every kept name, so the first stop finds the same prefix as a search
    // from the other end.
    private func bounded(_ names: [SecretName], budget: Int) throws -> String {
        let descriptions = names.map(\.description)
        let full = descriptions.joined(separator: "\n")
        guard full.count > budget else {
            return full
        }
        var keptLength = 0
        var taken = 0
        while taken < descriptions.count {
            let candidate = keptLength + descriptions[taken].count + (taken == 0 ? 0 : 1)
            let omitted = descriptions.count - taken - 1
            let withMark = omitted > 0 ? candidate + Self.more(omitted).count : candidate
            if withMark > budget {
                break
            }
            keptLength = candidate
            taken += 1
        }
        guard taken > 0 else {
            throw tooLong
        }
        let shown = descriptions.prefix(taken).joined(separator: "\n")
        return shown + Self.more(descriptions.count - taken)
    }

    private static func more(_ count: Int) -> String {
        "\n" + String(localized: "And \(count) more.", bundle: .app)
    }

    private func fitting(_ text: String) throws -> String {
        guard text.count <= Self.reasonLimit else {
            throw tooLong
        }
        return text
    }

    private func shortening(
        _ head: String, _ middle: String, _ end: String, mark: (Int) -> String
    ) throws -> String {
        if head.count + middle.count + end.count <= Self.reasonLimit {
            return head + middle + end
        }
        let kept = Self.reasonLimit - head.count - end.count - mark(middle.count).count
        guard kept >= 0 else {
            throw tooLong
        }
        return head + middle.prefix(kept) + mark(middle.count - kept) + end
    }

    private var tooLong: AskKeyError {
        AskKeyError(.invalidInput, localized: "the secret names and program path do not fit in the approval dialog")
    }

    private static func shown(_ text: String) -> String {
        var escaped = ""
        var previous: UInt8?
        for byte in text.utf8 {
            defer { previous = byte }
            switch byte {
            case UInt8(ascii: " ") where previous == byte:
                escaped += "\\x20"
            case UInt8(ascii: "\\"), UInt8(ascii: "\""):
                escaped += "\\" + String(UnicodeScalar(byte))
            case 0x20...0x7E:
                escaped.unicodeScalars.append(UnicodeScalar(byte))
            default:
                escaped += (byte < 0x10 ? "\\x0" : "\\x") + String(byte, radix: 16)
            }
        }
        let needsQuotes = text.isEmpty || escaped.contains(" ") || escaped.contains("\\\"")
        return needsQuotes ? "\"\(escaped)\"" : escaped
    }
}
