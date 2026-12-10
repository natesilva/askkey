import Foundation

public struct Secret: Equatable, Sendable {
    public let name: SecretName
    public let created: Date?
    public let modified: Date?

    public init(name: SecretName, created: Date? = nil, modified: Date? = nil) {
        self.name = name
        self.created = created
        self.modified = modified
    }
}
