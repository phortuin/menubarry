import AppKit

@main
@MainActor
final class MenubarryApp: NSObject, NSApplicationDelegate {
    private var menuBar: MenuBar?

    static func main() {
        let app = NSApplication.shared
        let delegate = MenubarryApp()
        app.delegate = delegate
        // The application holds its delegate weakly.
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBar = MenuBar()
    }
}
