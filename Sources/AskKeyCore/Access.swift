import Foundation

public enum Access: Sendable {
    case get(SecretName)
    case exec([SecretName], program: String, arguments: [String])
    case replace(SecretName)
    case delete(SecretName)
    case show(SecretName)

    // The system cuts the reason of an approval dialog at 512 characters without a mark.
    static let reasonLimit = 500

    var names: [SecretName] {
        switch self {
        case .get(let name), .replace(let name), .delete(let name), .show(let name): [name]
        case .exec(let names, _, _): names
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
        case .exec(let names, let program, let arguments):
            let list = names.map(\.description).joined(separator: "\n")
            let path = Self.shown(program)
            let one = names.count == 1
            let head =
                one
                ? text("dialog.exec.one", "run a program with this secret:\n\n\(list)\n\nProgram: \(path)")
                : text("dialog.exec.many", "run a program with these secrets:\n\n\(list)\n\nProgram: \(path)")
            let end =
                one
                ? text("dialog.exec.end.one", "\n\nThe program receives the value")
                : text("dialog.exec.end.many", "\n\nThe program receives the values")
            guard !arguments.isEmpty else {
                return try fitting(head + end)
            }
            return try shortening(
                head + text("dialog.exec.arguments", "\nArguments: "),
                arguments.map(Self.shown).joined(separator: " "), end
            ) { text("dialog.exec.omitted", " [\($0) more characters not shown]") }
        }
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
        AskKeyError(.invalidInput, "the secret names and program path do not fit in the approval dialog")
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
