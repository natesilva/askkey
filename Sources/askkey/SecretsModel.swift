import AppKit
import AskKeyCore
import Observation

@MainActor
@Observable
final class SecretsModel {
    enum Selection: Hashable {
        case secret(SecretName)
        case setup
    }

    private let store: SecretStore
    private let pasteboard: (String) -> Void
    private let showTimeout: Duration
    private var hideTask: Task<Void, Never>?

    private(set) var secrets: [Secret] = []
    private(set) var selection: Selection?
    private(set) var shownValue: Data?
    private(set) var message: String?
    private(set) var isBusy = false
    var query = ""
    var isAdding = false
    var findRequested = false

    init(
        store: SecretStore,
        pasteboard: @escaping (String) -> Void,
        showTimeout: Duration = .seconds(30)
    ) {
        self.store = store
        self.pasteboard = pasteboard
        self.showTimeout = showTimeout
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didResignActiveNotification) {
                self?.hide()
            }
        }
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) {
                self?.load()
            }
        }
    }

    var selectedName: SecretName? {
        guard case .secret(let name) = selection else { return nil }
        return name
    }

    var selectedSecret: Secret? {
        guard let name = selectedName else { return nil }
        return secrets.first { $0.name == name }
    }

    var visibleSecrets: [Secret] {
        secrets.filter { query.isEmpty || $0.name.description.range(of: query, options: .caseInsensitive) != nil }
    }

    func load() {
        do {
            try refresh()
            message = nil
        } catch {
            message = text(of: error)
        }
    }

    func select(_ selection: Selection?) {
        hide()
        message = nil
        self.selection = selection
    }

    func clearMessage() {
        message = nil
    }

    func add(name: String, value: String) async -> Bool {
        guard let name = validatedName(name), let value = validatedValue(value) else { return false }
        let stored: Void? = await perform { try $0.add(name, value: value) }
        guard stored != nil else { return false }
        selection = .secret(name)
        return true
    }

    func show() async {
        guard let name = selectedName else { return }
        hide()
        guard let value = await release(name), selectedName == name else { return }
        guard String(data: value, encoding: .utf8) != nil else {
            message = String(localized: "This value is not text.")
            return
        }
        shownValue = value
        scheduleHide()
    }

    func hide() {
        hideTask?.cancel()
        hideTask = nil
        shownValue = nil
    }

    func copy() async {
        guard let name = selectedName else { return }
        let value: Data
        if let shownValue {
            value = shownValue
        } else {
            guard let released = await release(name) else { return }
            value = released
        }
        guard let text = String(data: value, encoding: .utf8) else {
            message = String(localized: "This value is not text.")
            return
        }
        pasteboard(text)
    }

    func replace(value: String) async -> Bool {
        guard let name = selectedName, let value = validatedValue(value) else { return false }
        let replaced: Void? = await perform(activating: true) { try $0.replace(name, value: value) }
        guard replaced != nil else { return false }
        hide()
        return true
    }

    func delete() async -> Bool {
        guard let name = selectedName else { return false }
        let deleted: Void? = await perform(activating: true) { try $0.remove(name) }
        return deleted != nil
    }

    private func release(_ name: SecretName) async -> Data? {
        let values: [SecretName: Data]? = await perform(activating: true) { try $0.release(.show(name)) }
        return values?[name]
    }

    private func perform<T: Sendable>(
        activating: Bool = false,
        _ body: @escaping @Sendable (SecretStore) throws -> T
    ) async -> T? {
        guard !isBusy else { return nil }
        isBusy = true
        message = nil
        defer { isBusy = false }
        if activating {
            NSApp?.activate()
        }
        let store = self.store
        do {
            let result = try await Task.detached { try body(store) }.value
            try refresh()
            return result
        } catch {
            try? refresh()
            message = text(of: error)
            return nil
        }
    }

    private func refresh() throws {
        secrets = try store.list()
        if let name = selectedName, !secrets.contains(where: { $0.name == name }) {
            hide()
            selection = nil
        }
    }

    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task { [showTimeout] in
            try? await Task.sleep(for: showTimeout)
            guard !Task.isCancelled else { return }
            self.hide()
        }
    }

    private func validatedName(_ name: String) -> SecretName? {
        do {
            return try SecretName(name)
        } catch {
            message = text(of: error)
            return nil
        }
    }

    private func validatedValue(_ value: String) -> Data? {
        guard !value.isEmpty else {
            message = text(of: AskKeyError(.invalidInput, localized: "the value is empty"))
            return nil
        }
        return Data(value.utf8)
    }

    private func text(of error: any Error) -> String {
        guard let error = error as? AskKeyError else { return error.localizedDescription }
        switch error.status {
        case .refused:
            return String(localized: "The request was not approved.")
        case .nameExists:
            return String(localized: "A secret with this name already exists.")
        case .unreadable:
            return String(localized: "macOS cannot find the stored value for this secret.")
        default:
            return sentence(error.message)
        }
    }

    private func sentence(_ message: String) -> String {
        guard let first = message.first else { return message }
        let capitalized = first.isUppercase ? message : String(first).uppercased() + message.dropFirst()
        return capitalized.hasSuffix(".") ? capitalized : capitalized + "."
    }

    static func copyToPasteboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.prepareForNewContents(with: .currentHostOnly)
        pasteboard.setString(text, forType: .string)
        pasteboard.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
    }
}
