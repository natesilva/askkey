import AppKit
import Foundation
import LocalAuthentication
import Testing

@testable import AskKeyCore
@testable import askkey

@MainActor
private func model(
    _ keychain: FakeKeychain,
    approver: any Approver = FakeApprover(),
    accessControl: (@Sendable () throws -> SecAccessControl)? = nil,
    pasteboard: @escaping (String) -> Void = { _ in },
    showTimeout: Duration = .seconds(30),
    defaults: UserDefaults = MemoryDefaults(),
    now: @escaping () -> Date = Date.init
) -> SecretsModel {
    let store =
        if let accessControl {
            SecretStore(keychain: keychain, approver: approver, accessControl: accessControl)
        } else {
            SecretStore(keychain: keychain, approver: approver)
        }
    return SecretsModel(store: store, pasteboard: pasteboard, showTimeout: showTimeout, defaults: defaults, now: now)
}

private func dated(_ keychain: FakeKeychain, _ raw: String, created: Date? = nil, modified: Date? = nil) throws {
    let name = try SecretName(raw)
    if let created { keychain.created[name] = created }
    if let modified { keychain.modified[name] = modified }
}

private let value = Data("secret".utf8)

private func keychain(_ secrets: [String]) throws -> FakeKeychain {
    let keychain = FakeKeychain()
    for raw in secrets {
        let name = try SecretName(raw)
        keychain.names.insert(name)
        keychain.values[name] = value
    }
    return keychain
}

@MainActor
private func selected(_ model: SecretsModel, _ name: SecretName) {
    model.select(.secret(name))
}

// MARK: - List and refresh

@Test @MainActor func listsSecretsSortedByName() throws {
    let subject = model(try keychain(["b", "a"]))

    subject.load()

    #expect(subject.secrets.map(\.name.description) == ["a", "b"])
}

@Test @MainActor func showsOnlyTheNamesThatContainTheQuery() throws {
    let subject = model(try keychain(["alpha", "Beta", "gamma"]))
    subject.load()
    #expect(subject.groups.flatMap { $0.secrets.map(\.name.description) } == ["Beta", "alpha", "gamma"])

    subject.query = "BETA"
    #expect(subject.groups.flatMap { $0.secrets.map(\.name.description) } == ["Beta"])

    subject.query = "a"
    #expect(subject.groups.flatMap { $0.secrets.map(\.name.description) } == ["Beta", "alpha", "gamma"])

    subject.query = "zzz"
    #expect(subject.groups.allSatisfy { $0.secrets.isEmpty })

    subject.query = ""
    #expect(subject.groups.flatMap { $0.secrets.map(\.name.description) } == ["Beta", "alpha", "gamma"])
}

@Test @MainActor func refreshesTheListAfterEachAction() async throws {
    let subject = model(FakeKeychain())
    subject.load()
    #expect(subject.secrets.isEmpty)

    #expect(await subject.add(name: "token", value: "secret"))
    #expect(subject.secrets.map(\.name.description) == ["token"])

    #expect(await subject.delete())
    #expect(subject.secrets.isEmpty)
}

// MARK: - Add

@Test @MainActor func addsWithoutApproval() async throws {
    let keychain = FakeKeychain()
    let approver = FakeApprover()
    let subject = model(keychain, approver: approver)
    subject.load()

    #expect(await subject.add(name: "token", value: "secret"))

    let name = try SecretName("token")
    #expect(approver.requests.isEmpty)
    #expect(keychain.values[name] == value)
    #expect(keychain.names == [name])
    #expect(subject.selection == .secret(name))
    #expect(subject.message == nil)
}

@Test @MainActor func rejectsAnInvalidName() async throws {
    let keychain = FakeKeychain()
    let subject = model(keychain)
    subject.load()

    #expect(await subject.add(name: "-token", value: "secret") == false)

    #expect(keychain.names.isEmpty)
    #expect(keychain.values.isEmpty)
    #expect(
        subject.message
            == "A name has 1 to 128 characters: an ASCII letter or '_' first, then ASCII letters, digits, or '_'."
    )
}

@Test @MainActor func rejectsANameWithASeparator() async throws {
    let keychain = try keychain(["token"])
    let subject = model(keychain)
    subject.load()

    #expect(await subject.add(name: "github-token", value: "secret") == false)

    #expect(subject.secrets.map(\.name.description) == ["token"])
    #expect(keychain.values[try SecretName("token")] == value)
}

@Test @MainActor func rejectsANameThatExists() async throws {
    let keychain = try keychain(["token"])
    let subject = model(keychain)
    subject.load()

    #expect(await subject.add(name: "token", value: "other") == false)

    #expect(keychain.values[try SecretName("token")] == value)
    #expect(subject.message == "A secret with this name already exists.")
}

@Test @MainActor func rejectsAnEmptyValue() async {
    let keychain = FakeKeychain()
    let subject = model(keychain)
    subject.load()

    #expect(await subject.add(name: "token", value: "") == false)

    #expect(keychain.names.isEmpty)
    #expect(keychain.values.isEmpty)
    #expect(subject.message == "The value is empty.")
}

@Test @MainActor func rejectsAValueThatIsNotSingleLineText() async throws {
    let keychain = FakeKeychain()
    let subject = model(keychain)
    subject.load()

    #expect(await subject.add(name: "token", value: "a\nb") == false)
    #expect(keychain.names.isEmpty)
    #expect(subject.message == "The value must be single-line text.")

    #expect(await subject.add(name: "token", value: "a\rb") == false)
    #expect(subject.message == "The value must be single-line text.")

    #expect(await subject.add(name: "token", value: "a\u{0000}b") == false)
    #expect(keychain.values.isEmpty)
    #expect(subject.message == "The value must be single-line text.")
}

@Test @MainActor func storesNothingWhenTheProtectionCannotBeAttached() async {
    let keychain = FakeKeychain()
    let subject = model(keychain, accessControl: {
        throw AskKeyError(.approvalNotPossible, "cannot protect the secret")
    })
    subject.load()

    #expect(await subject.add(name: "token", value: "secret") == false)

    #expect(keychain.names.isEmpty)
    #expect(keychain.values.isEmpty)
    #expect(subject.message == "Cannot protect the secret.")
}

@Test @MainActor func showsStoreFailuresAsSentences() async throws {
    let keychain = try keychain(["token"])
    let approver = FakeApprover()
    let subject = model(keychain, approver: approver)
    subject.load()
    selected(subject, try SecretName("token"))
    approver.refusal = AskKeyError(.timeLimit, "there was no answer within the time limit")

    await subject.show()

    #expect(subject.message == "There was no answer within the time limit.")
}

// MARK: - Sort and groups

@Test @MainActor func sortsByNameInBothDirections() throws {
    let subject = model(try keychain(["b", "a", "c"]))
    subject.load()
    #expect(subject.groups.map { $0.secrets.map(\.name.description) } == [["a", "b", "c"]])

    subject.setSort(.init(field: .name, ascending: false))

    #expect(subject.groups.map { $0.secrets.map(\.name.description) } == [["c", "b", "a"]])
}

@Test @MainActor func sortsByDateInBothDirections() throws {
    let keychain = try keychain(["a", "b", "c"])
    try dated(keychain, "a", modified: Date(timeIntervalSince1970: 100))
    try dated(keychain, "b", modified: Date(timeIntervalSince1970: 300))
    try dated(keychain, "c", modified: Date(timeIntervalSince1970: 200))
    let subject = model(keychain)
    subject.load()

    subject.setSort(.init(field: .modified, ascending: false))
    #expect(subject.groups.flatMap { $0.secrets.map(\.name.description) } == ["b", "c", "a"])

    subject.setSort(.init(field: .modified, ascending: true))
    #expect(subject.groups.flatMap { $0.secrets.map(\.name.description) } == ["a", "c", "b"])
}

@Test @MainActor func groupsByTimeWhenSortedByDate() throws {
    var calendar = Calendar.current
    calendar.firstWeekday = 1
    let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12)))
    let startOfToday = calendar.startOfDay(for: now)
    let startOfYesterday = try #require(calendar.date(byAdding: .day, value: -1, to: startOfToday))
    let startOfWeek = try #require(calendar.dateInterval(of: .weekOfYear, for: now)?.start)
    let keychain = try keychain(["today", "yesterday", "this_week", "earlier"])
    try dated(keychain, "today", modified: startOfToday.addingTimeInterval(60))
    try dated(keychain, "yesterday", modified: startOfYesterday.addingTimeInterval(60))
    try dated(keychain, "this_week", modified: startOfWeek.addingTimeInterval(60))
    try dated(keychain, "earlier", modified: calendar.date(byAdding: .day, value: -30, to: now))
    let subject = model(keychain, now: { now })
    subject.load()

    subject.setSort(.init(field: .modified, ascending: false))
    #expect(subject.groups.map(\.title) == [.today, .yesterday, .thisWeek, .earlier])
    #expect(subject.groups[0].secrets.map(\.name.description) == ["today"])

    subject.setSort(.init(field: .modified, ascending: true))
    #expect(subject.groups.map(\.title) == [.earlier, .thisWeek, .yesterday, .today])
}

@Test @MainActor func movesSecretsToTheRightHeadingWhenTheDayChanges() throws {
    let calendar = Calendar.current
    let firstDay = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12)))
    let clock = Clock(firstDay)
    let keychain = try keychain(["token"])
    try dated(keychain, "token", modified: firstDay)
    let subject = model(keychain, now: { clock.date })
    subject.load()
    subject.setSort(.init(field: .modified, ascending: false))
    #expect(subject.groups.map(\.title) == [.today])

    clock.date = try #require(calendar.date(byAdding: .day, value: 10, to: firstDay))
    subject.load()

    #expect(subject.groups.map(\.title) == [.earlier])
}

@Test @MainActor func hasNoHeadingsWhenSortedByName() throws {
    let keychain = try keychain(["a", "b"])
    try dated(keychain, "a", modified: Date(timeIntervalSince1970: 100))
    let subject = model(keychain)
    subject.load()

    #expect(subject.groups.count == 1)
    #expect(subject.groups[0].title == nil)
}

@Test @MainActor func putsSecretsWithoutTheDateLastInBothDirections() throws {
    let keychain = try keychain(["dated", "undated"])
    try dated(keychain, "dated", created: Date(timeIntervalSince1970: 100))
    let subject = model(keychain)
    subject.load()

    subject.setSort(.init(field: .created, ascending: false))
    #expect(subject.groups.flatMap { $0.secrets.map(\.name.description) } == ["dated", "undated"])
    #expect(subject.groups.last?.title == nil)

    subject.setSort(.init(field: .created, ascending: true))
    #expect(subject.groups.flatMap { $0.secrets.map(\.name.description) } == ["dated", "undated"])
}

@Test @MainActor func offersOnlyTheFieldsThatHaveDates() throws {
    let keychain = try keychain(["token"])
    let subject = model(keychain)
    subject.load()
    #expect(subject.availableFields == [.name])

    try dated(keychain, "token", modified: Date(timeIntervalSince1970: 100))
    subject.load()

    #expect(subject.availableFields == [.name, .modified])
}

@Test @MainActor func remembersTheSortBetweenLaunches() throws {
    let defaults = MemoryDefaults()
    let keychain = try keychain(["token"])
    let first = model(keychain, defaults: defaults)
    first.setSort(.init(field: .modified, ascending: false))

    let second = model(keychain, defaults: defaults)

    #expect(second.sort == .init(field: .modified, ascending: false))
}

@Test @MainActor func fallsBackToNameForAnUnknownStoredSort() throws {
    let defaults = MemoryDefaults()
    defaults.set("lastUsed", forKey: "sortField")

    let subject = model(FakeKeychain(), defaults: defaults)

    #expect(subject.sort == .default)
}

// MARK: - Changes outside the window

@Test @MainActor func loadsChangesMadeOutsideTheWindow() async throws {
    let keychain = FakeKeychain()
    let subject = model(keychain)
    subject.load()
    // The init schedules its notification observers as tasks; let them subscribe.
    try await Task.sleep(for: .milliseconds(50))

    keychain.names.insert(try SecretName("outside"))
    keychain.values[try SecretName("outside")] = value
    NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil)

    // The refresh runs on a Task of its own, so the result arrives after an
    // unbounded number of scheduling hops.
    var refreshed = false
    for _ in 0..<40 {
        if subject.secrets.map(\.name.description) == ["outside"] { refreshed = true; break }
        try await Task.sleep(for: .milliseconds(50))
    }

    #expect(refreshed)
}

@Test @MainActor func refreshesTheListAfterAFailedAction() async throws {
    let keychain = FakeKeychain()
    let subject = model(keychain)
    subject.load()
    keychain.names.insert(try SecretName("token"))
    keychain.values[try SecretName("token")] = value

    #expect(await subject.add(name: "token", value: "other") == false)

    #expect(subject.secrets.map(\.name.description) == ["token"])
    #expect(subject.message == "A secret with this name already exists.")
}

@Test @MainActor func clearsTheSelectionWhenTheSelectedSecretIsGone() async throws {
    let keychain = try keychain(["token"])
    let subject = model(keychain)
    subject.load()
    selected(subject, try SecretName("token"))
    await subject.show()
    #expect(subject.shownValue == value)

    keychain.names.remove(try SecretName("token"))
    keychain.values.removeValue(forKey: try SecretName("token"))
    NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil)
    try await Task.sleep(for: .milliseconds(100))

    #expect(subject.selection == nil)
    #expect(subject.shownValue == nil)
}

// MARK: - Show and hide

@Test @MainActor func showsAValueAfterOneApproval() async throws {
    let approver = FakeApprover()
    let subject = model(try keychain(["token"]), approver: approver)
    subject.load()
    selected(subject, try SecretName("token"))

    await subject.show()

    #expect(subject.shownValue == value)
    #expect(approver.requests.count == 1)

    subject.hide()
    await subject.show()

    #expect(subject.shownValue == value)
    #expect(approver.requests.count == 2)
}

@Test @MainActor func showsNothingWhenTheDialogIsRefused() async throws {
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "the request was not approved")
    let subject = model(try keychain(["token"]), approver: approver)
    subject.load()
    selected(subject, try SecretName("token"))

    await subject.show()

    #expect(subject.shownValue == nil)
    #expect(subject.message == "The request was not approved.")
}

@Test @MainActor func doesNotShowAValueUnderAnotherName() async throws {
    let keychain = try keychain(["a_secret", "b_secret"])
    keychain.values[try SecretName("a_secret")] = Data("VALUE-A".utf8)
    let approver = GatedApprover()
    let subject = model(keychain, approver: approver)
    subject.load()
    selected(subject, try SecretName("a_secret"))

    let showing = Task { await subject.show() }
    while !approver.hasEntered {
        await Task.yield()
    }
    selected(subject, try SecretName("b_secret"))
    approver.proceed.signal()
    await showing.value

    #expect(subject.shownValue == nil)
}

@Test @MainActor func saysThatAValueIsNotText() async throws {
    let keychain = try keychain(["token"])
    keychain.values[try SecretName("token")] = Data([255, 254, 65])
    let copied = Box()
    let subject = model(keychain, pasteboard: { copied.text = $0 })
    subject.load()
    selected(subject, try SecretName("token"))

    await subject.show()

    #expect(subject.shownValue == nil)
    #expect(subject.message == "This value is not text.")

    await subject.copy()

    #expect(copied.text == nil)
    #expect(subject.message == "This value is not text.")
}

@Test @MainActor func hidesAValueAfterTheTimeout() async throws {
    let subject = model(try keychain(["token"]), showTimeout: .milliseconds(50))
    subject.load()
    selected(subject, try SecretName("token"))
    await subject.show()
    #expect(subject.shownValue == value)

    try await Task.sleep(for: .milliseconds(300))

    #expect(subject.shownValue == nil)
}

@Test @MainActor func hidesAValueWhenTheSelectionChanges() async throws {
    let subject = model(try keychain(["token", "other"]))
    subject.load()
    selected(subject, try SecretName("token"))
    await subject.show()

    selected(subject, try SecretName("other"))

    #expect(subject.shownValue == nil)
}

@Test @MainActor func hidesAValueWhenTheAppBecomesInactive() async throws {
    let subject = model(try keychain(["token"]))
    subject.load()
    selected(subject, try SecretName("token"))
    await subject.show()

    NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: nil)
    try await Task.sleep(for: .milliseconds(100))

    #expect(subject.shownValue == nil)
}

@Test @MainActor func hidesAValueWhenTheWindowCloses() async throws {
    let subject = model(try keychain(["token"]))
    subject.load()
    selected(subject, try SecretName("token"))
    await subject.show()

    subject.hide()

    #expect(subject.shownValue == nil)
}

// MARK: - Copy

@Test @MainActor func copiesAValueAfterApprovalWithoutShowingIt() async throws {
    let approver = FakeApprover()
    let copied = Box()
    let subject = model(try keychain(["token"]), approver: approver, pasteboard: { copied.text = $0 })
    subject.load()
    selected(subject, try SecretName("token"))

    await subject.copy()

    #expect(copied.text == "secret")
    #expect(subject.shownValue == nil)
    #expect(approver.requests.count == 1)
}

@Test @MainActor func copiesAShownValueWithoutApproval() async throws {
    let approver = FakeApprover()
    let copied = Box()
    let subject = model(try keychain(["token"]), approver: approver, pasteboard: { copied.text = $0 })
    subject.load()
    selected(subject, try SecretName("token"))
    await subject.show()

    await subject.copy()

    #expect(copied.text == "secret")
    #expect(approver.requests.count == 1)
}

@Test @MainActor func leavesThePasteboardAloneWhenTheDialogIsRefused() async throws {
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "the request was not approved")
    let copied = Box()
    let subject = model(try keychain(["token"]), approver: approver, pasteboard: { copied.text = $0 })
    subject.load()
    selected(subject, try SecretName("token"))

    await subject.copy()

    #expect(copied.text == nil)
    #expect(subject.message == "The request was not approved.")
}

// MARK: - Replace and delete

@Test @MainActor func replacesAValueAfterApproval() async throws {
    let keychain = try keychain(["token"])
    let approver = FakeApprover()
    let subject = model(keychain, approver: approver)
    subject.load()
    selected(subject, try SecretName("token"))

    #expect(await subject.replace(value: "new"))

    #expect(keychain.values[try SecretName("token")] == Data("new".utf8))
    #expect(keychain.names == [try SecretName("token")])
    #expect(approver.requests.count == 1)
}

@Test @MainActor func changesNothingWhenAReplacementIsRefused() async throws {
    let keychain = try keychain(["token"])
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "the request was not approved")
    let subject = model(keychain, approver: approver)
    subject.load()
    selected(subject, try SecretName("token"))

    #expect(await subject.replace(value: "new") == false)

    #expect(keychain.values[try SecretName("token")] == value)
}

@Test @MainActor func deletesASecretAfterApproval() async throws {
    let keychain = try keychain(["token"])
    let approver = FakeApprover()
    let subject = model(keychain, approver: approver)
    subject.load()
    selected(subject, try SecretName("token"))

    #expect(await subject.delete())

    #expect(keychain.names.isEmpty)
    #expect(keychain.values.isEmpty)
    #expect(subject.selection == nil)
    #expect(approver.requests.count == 1)
}

@Test @MainActor func keepsASecretWhenADeletionIsRefused() async throws {
    let keychain = try keychain(["token"])
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "the request was not approved")
    let subject = model(keychain, approver: approver)
    subject.load()
    selected(subject, try SecretName("token"))

    #expect(await subject.delete() == false)

    #expect(keychain.names.contains(try SecretName("token")))
    #expect(keychain.values[try SecretName("token")] == value)
    #expect(subject.selection == .secret(try SecretName("token")))
    #expect(subject.message == "The request was not approved.")
}

// MARK: - Entries that cannot be read

@Test @MainActor func keepsReplaceAndDeleteAvailableForAnUnreadableValue() async throws {
    let keychain = try keychain(["token"])
    keychain.values.removeValue(forKey: try SecretName("token"))
    let subject = model(keychain)
    subject.load()
    selected(subject, try SecretName("token"))

    await subject.show()

    #expect(subject.shownValue == nil)
    #expect(subject.message == "macOS cannot find the stored value for this secret.")

    #expect(await subject.replace(value: "new"))
    #expect(keychain.values[try SecretName("token")] == Data("new".utf8))

    #expect(await subject.delete())
    #expect(keychain.names.isEmpty)
}

private final class Box {
    var text: String?
}

private final class Clock {
    var date: Date

    init(_ date: Date) {
        self.date = date
    }
}

private final class MemoryDefaults: UserDefaults {
    private var storage: [String: Any] = [:]

    override func object(forKey key: String) -> Any? { storage[key] }

    override func set(_ value: Any?, forKey key: String) { storage[key] = value }

    override func string(forKey key: String) -> String? { storage[key] as? String }
}

private final class GatedApprover: Approver, @unchecked Sendable {
    private let lock = NSLock()
    private var entered = false
    let proceed = DispatchSemaphore(value: 0)

    var hasEntered: Bool {
        lock.lock()
        defer { lock.unlock() }
        return entered
    }

    func approve(reason: String) throws -> LAContext {
        lock.lock()
        entered = true
        lock.unlock()
        proceed.wait()
        return LAContext()
    }
}
