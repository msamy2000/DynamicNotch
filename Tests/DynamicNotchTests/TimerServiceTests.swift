import Foundation
import Testing
@testable import DynamicNotch

@Suite("TimerService Tests")
@MainActor
struct TimerServiceTests {
    @Test("Start, tick, progress, and completion")
    func timerLifecycle() {
        let svc = TimerService(shortcutRunner: nil)
        var completed = false
        svc.onComplete = { _ in completed = true }

        svc.start(mode: .focus, duration: 10)
        #expect(svc.isRunning == true)
        #expect(svc.isFocusActive == true)
        #expect(svc.progress == 0.0)

        svc.tick(by: 5)
        #expect(svc.remaining == 5)
        #expect(svc.progress == 0.5)
        #expect(svc.formattedRemaining == "00:05")

        svc.tick(by: 5)
        #expect(svc.remaining == 0)
        #expect(svc.isRunning == false)
        #expect(completed == true)
    }

    @Test("Focus mode triggers optional shortcut runner")
    func focusShortcutTrigger() {
        final class Box: @unchecked Sendable { var name: String? }
        let box = Box()
        let svc = TimerService { name in box.name = name }
        svc.start(mode: .focus, duration: 60, focusShortcutName: "Deep Work")
        #expect(box.name == "Deep Work")
        svc.reset()
    }
}
