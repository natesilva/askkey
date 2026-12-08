import SwiftUI

struct WindowSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 10) {
            Text(title).font(.headline)
            content
        }
    }
}
