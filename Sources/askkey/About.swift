import AppKit

@MainActor
enum About {
    static func show() {
        NSApp.orderFrontStandardAboutPanel(options: [.credits: copyright])
        NSApp.activate()
    }

    private static var copyright: NSAttributedString {
        let author = "Nate Silva"
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        let text = NSMutableAttributedString(
            string: String(localized: "Copyright © 2026 \(author)"),
            attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: centered,
            ])
        if let url = URL(string: "https://natesilva.dev") {
            text.addAttribute(.link, value: url, range: (text.string as NSString).range(of: author))
        }
        return text
    }
}
