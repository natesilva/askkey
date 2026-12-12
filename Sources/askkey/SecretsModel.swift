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

    enum SortField: String, CaseIterable, Hashable {
        case name
        case created
        case modified
    }

    struct Sort: Equatable {
        var field: SortField
        var ascending: Bool

        static let `default` = Sort(field: .name, ascending: true)
    }

    enum GroupTitle: String, CaseIterable {
        case today
        case yesterday
        case thisWeek
        case earlier
    }

    struct Group: Identifiable {
        let title: GroupTitle?
        let secrets: [Secret]

        var id: String { title?.rawValue ?? "rows" }
    }

    private static let sortFieldKey = "sortField"
    private static let sortAscendingKey = "sortAscending"

    private let store: SecretStore
    private let pasteboard: (String) -> Void
    private let showTimeout: Duration
    private let defaults: UserDefaults
    private let now: () -> Date
    private var today: Date
    private var hideTask: Task<Void, Never>?

    private(set) var secrets: [Secret] = []
    private(set) var selection: Selection?
    private(set) var shownValue: Data?
    private(set) var message: String?
    private(set) var isBusy = false
    private(set) var sort: Sort
    var query = ""
    var isAdding = false
    var findRequested = false

    init(
        store: SecretStore,
        pasteboard: @escaping (String) -> Void,
        showTimeout: Duration = .seconds(30),
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.store = store
        self.pasteboard = pasteboard
        self.showTimeout = showTimeout
        self.defaults = defaults
        self.now = now
        today = now()
        let field = defaults.string(forKey: Self.sortFieldKey).flatMap(SortField.init(rawValue:)) ?? Sort.default.field
        let ascending = defaults.object(forKey: Self.sortAscendingKey) as? Bool ?? Sort.default.ascending
        sort = Sort(field: field, ascending: ascending)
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
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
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

    var availableFields: [SortField] {
        SortField.allCases.filter { field in
            field == .name || secrets.contains { date(of: $0, for: field) != nil }
        }
    }

    var groups: [Group] {
        let visible = secrets.filter { query.isEmpty || $0.name.description.range(of: query, options: .caseInsensitive) != nil }
        let sort = availableFields.contains(self.sort.field) ? self.sort : .default
        guard sort.field != .name else {
            return [Group(title: nil, secrets: visible.sorted { byName($0, $1, ascending: sort.ascending) })]
        }

        var buckets: [GroupTitle: [Secret]] = [:]
        var undated: [Secret] = []
        for secret in visible {
            guard let date = date(of: secret, for: sort.field) else {
                undated.append(secret)
                continue
            }
            buckets[title(for: date), default: []].append(secret)
        }
        for title in buckets.keys {
            buckets[title]?.sort { byDate($0, $1, field: sort.field, ascending: sort.ascending) }
        }

        let order: [GroupTitle] = sort.ascending ? [.earlier, .thisWeek, .yesterday, .today] : [.today, .yesterday, .thisWeek, .earlier]
        var groups = order.compactMap { title in buckets[title].map { Group(title: title, secrets: $0) } }
        if !undated.isEmpty {
            groups.append(Group(title: nil, secrets: undated.sorted { byName($0, $1, ascending: true) }))
        }
        return groups
    }

    func setSort(_ sort: Sort) {
        self.sort = sort
        defaults.set(sort.field.rawValue, forKey: Self.sortFieldKey)
        defaults.set(sort.ascending, forKey: Self.sortAscendingKey)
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
        today = now()
        secrets = try store.list()
        if let name = selectedName, !secrets.contains(where: { $0.name == name }) {
            hide()
            selection = nil
        }
    }

    private func date(of secret: Secret, for field: SortField) -> Date? {
        switch field {
        case .name: nil
        case .created: secret.created
        case .modified: secret.modified
        }
    }

    private func byName(_ lhs: Secret, _ rhs: Secret, ascending: Bool) -> Bool {
        ascending
            ? lhs.name.description < rhs.name.description
            : lhs.name.description > rhs.name.description
    }

    private func byDate(_ lhs: Secret, _ rhs: Secret, field: SortField, ascending: Bool) -> Bool {
        let left = date(of: lhs, for: field) ?? .distantPast
        let right = date(of: rhs, for: field) ?? .distantPast
        if left == right {
            return byName(lhs, rhs, ascending: true)
        }
        return ascending ? left < right : left > right
    }

    private func title(for date: Date) -> GroupTitle {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: today)
        guard
            let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday),
            let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start
        else {
            return .earlier
        }
        if date >= startOfToday {
            return .today
        }
        if date >= startOfYesterday {
            return .yesterday
        }
        return date >= startOfWeek ? .thisWeek : .earlier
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
