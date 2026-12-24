import CoreGraphics
import Testing
@testable import DynamicNotch

@Suite("HoverIntent Tests")
struct HoverIntentTests {
    @Test("Ignores fast cursor passes above velocity threshold")
    func ignoresFastPass() {
        let engine = HoverIntentEngine(config: HoverIntentConfig(velocityThreshold: 500, dwellDuration: 0.15, collapseDelay: 0.3))
        _ = engine.processPointer(point: CGPoint(x: 0, y: 900), isInsideTarget: false, timestamp: 1.0)
        // Move 200pt in 0.05s = 4000 pt/s (> 500)
        let state = engine.processPointer(point: CGPoint(x: 200, y: 900), isInsideTarget: true, timestamp: 1.05)
        #expect(state == .collapsed)
    }

    @Test("Dwells before expanding and uses generous collapse hysteresis")
    func dwellAndCollapseHysteresis() {
        let engine = HoverIntentEngine(config: HoverIntentConfig(velocityThreshold: 1000, dwellDuration: 0.16, collapseDelay: 0.30))
        let p = CGPoint(x: 700, y: 950)

        #expect(engine.processPointer(point: p, isInsideTarget: true, timestamp: 10.0) == .hovering)
        #expect(engine.processPointer(point: p, isInsideTarget: true, timestamp: 10.10) == .hovering)
        #expect(engine.processPointer(point: p, isInsideTarget: true, timestamp: 10.17) == .expanded)

        // Exit for 0.15s (< 0.30s) -> still expanded
        #expect(engine.processPointer(point: CGPoint(x: 500, y: 500), isInsideTarget: false, timestamp: 10.20) == .expanded)
        #expect(engine.processPointer(point: CGPoint(x: 500, y: 500), isInsideTarget: false, timestamp: 10.35) == .expanded)
        // Exit past 0.30s -> collapsed
        #expect(engine.processPointer(point: CGPoint(x: 500, y: 500), isInsideTarget: false, timestamp: 10.51) == .collapsed)
    }

    @Test("Swipe down expands and swipe up collapses")
    func swipeGestures() {
        let engine = HoverIntentEngine()
        #expect(engine.handleSwipe(.down) == .expanded)
        #expect(engine.handleSwipe(.up) == .collapsed)
    }
}
