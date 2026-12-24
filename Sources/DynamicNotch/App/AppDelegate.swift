import AppKit

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var notchController: NotchWindowController?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let controller = NotchWindowController()
        controller.start()
        self.notchController = controller
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
