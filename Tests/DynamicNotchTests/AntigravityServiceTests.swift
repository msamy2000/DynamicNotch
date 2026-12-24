import Foundation
import Testing
@testable import DynamicNotch

@Suite("AntigravityService Tests")
@MainActor
struct AntigravityServiceTests {
    @Test("Reloads AGYState from JSON file on disk")
    func reloadStateFromDisk() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let stateFile = tmpDir.appendingPathComponent("agy-state.json")
        let svc = AntigravityService(stateFileURL: stateFile)

        let sample = AGYState(status: .waitingInput, tool: "ask_question", message: "Approve?", progress: 0.4, updatedAt: 1234)
        let data = try JSONEncoder().encode(sample)
        try data.write(to: stateFile)

        let loaded = svc.reloadFromDisk()
        #expect(loaded == sample)
        #expect(svc.state.status == .waitingInput)
        #expect(svc.state.tool == "ask_question")
    }
}
