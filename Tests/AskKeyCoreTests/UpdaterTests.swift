import Testing

@testable import askkey

@MainActor @Test func onlyABuildWithAFeedAddressHasAnUpdater() {
    #expect(Updater.hasFeed(["SUFeedURL": "https://example.com/appcast.xml"]))
    #expect(!Updater.hasFeed(["CFBundleName": "askkey-dev"]))
    #expect(!Updater.hasFeed(nil))
}
