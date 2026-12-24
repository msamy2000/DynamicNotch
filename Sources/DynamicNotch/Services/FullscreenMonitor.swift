import AppKit
import Foundation
import Observation

@MainActor
@Observable
public final class FullscreenMonitor {
    public private(set) var isFullscreenActive: Bool = false
    public var onChange: ((Bool) -> Void)?

    private var timerTask: Task<Void, Never>?

    public init() {}

    public func startMonitoring() {
        stopMonitoring()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.checkFullscreen()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    public func stopMonitoring() {
        timerTask?.cancel()
        timerTask = nil
    }

    public func checkFullscreen() {
        guard let screen = NotchGeometry.builtInScreen() else { return }
        let full = Self.isFrontmostWindowFullscreen(on: screen)
        if full != isFullscreenActive {
            isFullscreenActive = full
            onChange?(full)
        }
    }

    public static func isFrontmostWindowFullscreen(on screen: NSScreen) -> Bool {
        // When a native macOS full-screen Space is active, the menu bar is hidden
        // and visibleFrame equals frame (or nearly equals it).
        let menuBarHidden = NSApplication.shared.currentSystemPresentationOptions.contains(.hideMenuBar)
        if menuBarHidden { return true }

        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return false }
        let pid = frontApp.processIdentifier
        guard let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }

        let screenFrame = screen.frame
        for win in windowList {
            guard let ownerPID = win[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID == pid,
                  let layer = win[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let boundsDict = win[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict)
            else { continue }

            if abs(bounds.width - screenFrame.width) < 2 && abs(bounds.height - screenFrame.height) < 2 {
                return true
            }
        }
        return false
    }
}
