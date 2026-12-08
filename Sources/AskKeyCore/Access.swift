public enum Access: Sendable {
    case get(SecretName)
    case exec([SecretName], program: String, arguments: [String])
    case replace(SecretName)
    case delete(SecretName)

    // The system cuts the reason of an approval dialog at 512 characters without a mark.
    static let reasonLimit = 500

    var names: [SecretName] {
        switch self {
        case .get(let name), .replace(let name), .delete(let name): [name]
        case .exec(let names, _, _): names
        }
    }

    func reason() throws -> String {
        switch self {
        case .get(let name):
            return try fitting("give the value of \(name) to the calling process")
        case .replace(let name):
            return try fitting("replace the value of \(name)")
        case .delete(let name):
            return try fitting("delete the secret \(name)")
        case .exec(let names, let program, let arguments):
            let list = names.map(\.description).joined(separator: ", ")
            let head = "give \(list) to \(Self.shown(program))"
            guard !arguments.isEmpty else {
                return try fitting(head)
            }
            return try shortening(
                head + " with arguments: ", arguments.map(Self.shown).joined(separator: " "))
        }
    }

    private func fitting(_ text: String) throws -> String {
        guard text.count <= Self.reasonLimit else {
            throw tooLong
        }
        return text
    }

    private func shortening(_ head: String, _ tail: String) throws -> String {
        if head.count + tail.count <= Self.reasonLimit {
            return head + tail
        }
        func mark(_ omitted: Int) -> String { " [\(omitted) more characters not shown]" }
        let kept = Self.reasonLimit - head.count - mark(tail.count).count
        guard kept >= 0 else {
            throw tooLong
        }
        return head + tail.prefix(kept) + mark(tail.count - kept)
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
