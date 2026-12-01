import SwiftUI

/// The placeholder menu of the menu bar item.
struct MenuContent: View {
    var body: some View {
        Link("menu.feedback", destination: Feedback.url())
        Button("menu.quit") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
