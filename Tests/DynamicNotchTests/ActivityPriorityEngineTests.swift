import Testing
@testable import DynamicNotch

@Suite("ActivityPriorityEngine Tests")
struct ActivityPriorityEngineTests {
    @Test("Higher priority preempts immediately")
    func higherPriorityPreempts() {
        let engine = ActivityPriorityEngine(minSwitchInterval: 0.5)
        let t0 = 100.0
        let np = ActivityItem(kind: .nowPlaying, title: "Song", updatedAt: t0)
        #expect(engine.upsert(np, now: t0).kind == .nowPlaying)

        let timer = ActivityItem(kind: .timer, title: "Focus", updatedAt: t0 + 0.05)
        #expect(engine.upsert(timer, now: t0 + 0.05).kind == .timer)

        let hud = ActivityItem(kind: .hud, title: "Volume", updatedAt: t0 + 0.06)
        #expect(engine.upsert(hud, now: t0 + 0.06).kind == .hud)
    }

    @Test("Quiet mode suppresses nowPlaying and agyActive but keeps timer and agyUrgent")
    func quietModeSuppression() {
        let engine = ActivityPriorityEngine()
        engine.quietModeEnabled = true

        _ = engine.upsert(ActivityItem(kind: .nowPlaying, title: "Music", updatedAt: 1))
        #expect(engine.currentPrimary.kind == .idle)

        _ = engine.upsert(ActivityItem(kind: .agyActive, title: "AGY", updatedAt: 2))
        #expect(engine.currentPrimary.kind == .idle)

        _ = engine.upsert(ActivityItem(kind: .timer, title: "Focus", updatedAt: 3))
        #expect(engine.currentPrimary.kind == .timer)

        _ = engine.upsert(ActivityItem(kind: .agyUrgent, title: "Question", updatedAt: 4))
        #expect(engine.currentPrimary.kind == .agyUrgent)
    }

    @Test("Removing active item falls back to next highest priority")
    func fallbackOnRemove() {
        let engine = ActivityPriorityEngine()
        _ = engine.upsert(ActivityItem(kind: .nowPlaying, title: "Track", updatedAt: 1))
        _ = engine.upsert(ActivityItem(kind: .timer, title: "Focus", updatedAt: 2))
        #expect(engine.currentPrimary.kind == .timer)

        let after = engine.remove(.timer, now: 3)
        #expect(after.kind == .nowPlaying)
    }
}
