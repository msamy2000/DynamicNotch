import Foundation
import Observation

public enum TimerMode: String, Sendable, CaseIterable {
    case focus = "Focus"
    case shortBreak = "Break"
    case custom = "Timer"
}

@MainActor
@Observable
public final class TimerService {
    public private(set) var mode: TimerMode = .focus
    public private(set) var totalDuration: TimeInterval = 25 * 60
    public private(set) var remaining: TimeInterval = 25 * 60
    public private(set) var isRunning: Bool = false

    private var timerTask: Task<Void, Never>?
    public var onTick: ((TimerService) -> Void)?
    public var onComplete: ((TimerService) -> Void)?
    public var shortcutRunner: (@Sendable (String) -> Void)?

    public init(shortcutRunner: (@Sendable (String) -> Void)? = TimerService.defaultShortcutRunner) {
        self.shortcutRunner = shortcutRunner
    }

    public var progress: Double {
        guard totalDuration > 0 else { return 0 }
        let elapsed = totalDuration - remaining
        return min(max(elapsed / totalDuration, 0.0), 1.0)
    }

    public var isFocusActive: Bool {
        isRunning && mode == .focus
    }

    public var formattedRemaining: String {
        let secs = max(0, Int(ceil(remaining)))
        let mins = secs / 60
        let remSecs = secs % 60
        return String(format: "%02d:%02d", mins, remSecs)
    }

    public func start(mode: TimerMode, duration: TimeInterval, focusShortcutName: String = "") {
        stopLoop()
        self.mode = mode
        self.totalDuration = max(1, duration)
        self.remaining = self.totalDuration
        self.isRunning = true

        if mode == .focus, !focusShortcutName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            shortcutRunner?(focusShortcutName)
        }

        startLoop()
        onTick?(self)
    }

    public func pause() {
        isRunning = false
        stopLoop()
        onTick?(self)
    }

    public func resume() {
        guard remaining > 0, !isRunning else { return }
        isRunning = true
        startLoop()
        onTick?(self)
    }

    public func reset(focusShortcutName: String = "") {
        let wasFocus = isFocusActive
        stopLoop()
        isRunning = false
        remaining = totalDuration
        if wasFocus, !focusShortcutName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            shortcutRunner?(focusShortcutName)
        }
        onTick?(self)
    }

    public func tick(by seconds: TimeInterval = 1.0) {
        guard isRunning else { return }
        remaining = max(0, remaining - seconds)
        onTick?(self)
        if remaining <= 0 {
            isRunning = false
            stopLoop()
            onComplete?(self)
        }
    }

    private func startLoop() {
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                self?.tick(by: 1.0)
            }
        }
    }

    private func stopLoop() {
        timerTask?.cancel()
        timerTask = nil
    }

    public static let defaultShortcutRunner: @Sendable (String) -> Void = { name in
        DispatchQueue.global(qos: .utility).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            process.arguments = ["run", name]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try? process.run()
        }
    }
}
