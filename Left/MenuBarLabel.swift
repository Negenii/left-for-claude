import SwiftUI

enum MenuBarStatus {
    case normal
    case loading
    case error
}

struct MenuBarLabel: View {
    let menuBarText: String?
    let status: MenuBarStatus

    private static let icon: NSImage = {
        let img = NSImage(named: "MenuBarIcon")!
        img.size = NSSize(width: 22, height: 22)
        img.isTemplate = true
        return img
    }()

    private var displayText: String? {
        switch status {
        case .loading: "↻"
        case .error: "⚠"
        case .normal: menuBarText
        }
    }

    var body: some View {
        Image(nsImage: Self.icon)
        if let displayText {
            Text(displayText)
        }
    }
}
