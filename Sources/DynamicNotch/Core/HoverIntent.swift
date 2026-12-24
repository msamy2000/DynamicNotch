import CoreGraphics
import Foundation

public enum NotchExpansionState: Equatable, Sendable {
    case collapsed
    case hovering
    case expanded
}

public enum SwipeDirection: Equatable, Sendable {
    case up
    case down
    case left
    case right
}

public struct HoverIntentConfig: Equatable, Sendable {
    public var velocityThreshold: CGFloat // pts/sec above which fast passes are ignored
    public var dwellDuration: TimeInterval // seconds cursor must dwell before expanding
    public var collapseDelay: TimeInterval // hysteresis before collapsing after exit

    public init(
        velocityThreshold: CGFloat = 950,
        dwellDuration: TimeInterval = 0.16,
        collapseDelay: TimeInterval = 0.32
    ) {
        self.velocityThreshold = velocityThreshold
        self.dwellDuration = dwellDuration
        self.collapseDelay = collapseDelay
    }
}

public final class HoverIntentEngine: @unchecked Sendable {
    public private(set) var state: NotchExpansionState = .collapsed
    public var config: HoverIntentConfig

    private var lastPoint: CGPoint?
    private var lastTimestamp: TimeInterval?
    private var dwellStartTimestamp: TimeInterval?
    private var exitTimestamp: TimeInterval?

    public init(config: HoverIntentConfig = HoverIntentConfig()) {
        self.config = config
    }

    @discardableResult
    public func processPointer(
        point: CGPoint,
        isInsideTarget: Bool,
        timestamp: TimeInterval
    ) -> NotchExpansionState {
        let velocity = computeVelocity(to: point, at: timestamp)
        lastPoint = point
        lastTimestamp = timestamp

        if isInsideTarget {
            exitTimestamp = nil

            switch state {
            case .collapsed:
                if velocity > config.velocityThreshold {
                    // Fast cursor pass: ignore and do not start dwell
                    dwellStartTimestamp = nil
                    return .collapsed
                }
                dwellStartTimestamp = timestamp
                state = .hovering
                return state

            case .hovering:
                if let start = dwellStartTimestamp {
                    if timestamp - start >= config.dwellDuration {
                        state = .expanded
                    }
                } else {
                    dwellStartTimestamp = timestamp
                }
                return state

            case .expanded:
                return .expanded
            }
        } else {
            dwellStartTimestamp = nil

            switch state {
            case .collapsed:
                return .collapsed
            case .hovering:
                state = .collapsed
                return .collapsed
            case .expanded:
                if let exitStart = exitTimestamp {
                    if timestamp - exitStart >= config.collapseDelay {
                        state = .collapsed
                        exitTimestamp = nil
                    }
                } else {
                    exitTimestamp = timestamp
                }
                return state
            }
        }
    }

    @discardableResult
    public func handleSwipe(_ direction: SwipeDirection) -> NotchExpansionState {
        switch direction {
        case .down:
            dwellStartTimestamp = nil
            exitTimestamp = nil
            state = .expanded
        case .up:
            dwellStartTimestamp = nil
            exitTimestamp = nil
            state = .collapsed
        case .left, .right:
            break
        }
        return state
    }

    public func forceCollapse() {
        dwellStartTimestamp = nil
        exitTimestamp = nil
        state = .collapsed
    }

    private func computeVelocity(to point: CGPoint, at timestamp: TimeInterval) -> CGFloat {
        guard let prev = lastPoint, let prevTime = lastTimestamp else {
            return 0
        }
        let dt = timestamp - prevTime
        guard dt > 0.0001 else { return 0 }
        let dx = point.x - prev.x
        let dy = point.y - prev.y
        return hypot(dx, dy) / CGFloat(dt)
    }
}
