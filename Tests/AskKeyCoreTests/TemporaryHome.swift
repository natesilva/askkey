import Foundation

struct TemporaryHome {
    let path = URL.temporaryDirectory.appending(path: "askkey-\(UUID())").path

    init() throws {
        try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
    }

    func remove() {
        try? FileManager.default.removeItem(atPath: path)
    }
}
