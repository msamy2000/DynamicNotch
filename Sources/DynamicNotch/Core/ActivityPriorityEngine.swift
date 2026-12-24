import Foundation

public enum ActivityKind: Int, Comparable, Sendable, CaseIterable {
    case idle = 0
    case agyActive = 1
    case nowPlaying = 2
    case timer = 3
    case agyUrgent = 4
    case hud = 5

    public static func < (lhs: ActivityKind, rhs: ActivityKind) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct ActivityItem: Equatable, Sendable {
    public let kind: ActivityKind
    public let title: String
    public let subtitle: String
    public let progress: Double?
    public let updatedAt: TimeInterval

    public init(
        kind: ActivityKind,
        title: String,
        subtitle: String = "",
        progress: Double? = nil,
        updatedAt: TimeInterval = 0
    ) {
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.progress = progress
        self.updatedAt = updatedAt
    }
}

public final class ActivityPriorityEngine: @unchecked Sendable {
    private var activeItems: [ActivityKind: ActivityItem] = [:]
    public private(set) var currentPrimary: ActivityItem = ActivityItem(kind: .idle, title: "")
    private var lastSwitchTimestamp: TimeInterval = 0
    public var minSwitchInterval: TimeInterval
    public var quietModeEnabled: Bool = false

    public init(minSwitchInterval: TimeInterval = 0.15) {
        self.minSwitchInterval = minSwitchInterval
    }

    @discardableResult
    public func upsert(_ item: ActivityItem, now: TimeInterval? = nil) -> ActivityItem {
        activeItems[item.kind] = item
        return resolve(now: now ?? item.updatedAt)
    }

    @discardableResult
    public func remove(_ kind: ActivityKind, now: TimeInterval = 0) -> ActivityItem {
        activeItems.removeValue(forKey: kind)
        return resolve(now: now)
    }

    @discardableResult
    public func resolve(now: TimeInterval = 0) -> ActivityItem {
        let candidates = activeItems.values.filter { item in
            if quietModeEnabled {
                return item.kind == .hud || item.kind == .agyUrgent || item.kind == .timer
            }
            return true
        }

        let best = candidates.max { lhs, rhs in
            if lhs.kind != rhs.kind {
                return lhs.kind < rhs.kind
            }
            return lhs.updatedAt < rhs.updatedAt
        } ?? ActivityItem(kind: .idle, title: "", updatedAt: now)

        // Same kind: update payload in-place without jitter
        if best.kind == currentPrimary.kind {
            currentPrimary = best
            return currentPrimary
        }

        // Higher priority preempts immediately
        if best.kind > currentPrimary.kind {
            currentPrimary = best
            lastSwitchTimestamp = now
            return currentPrimary
        }

        // Lower priority: if previous kind was removed, switch immediately;
        // otherwise respect minSwitchInterval to prevent jitter
        let previousStillPresent = activeItems[currentPrimary.kind] != nil
        if !previousStillPresent || (now - lastSwitchTimestamp >= minSwitchInterval) {
            currentPrimary = best
            lastSwitchTimestamp = now
        }

        return currentPrimary
    }

    public func allActiveItems() -> [ActivityItem] {
        activeItems.values.sorted { $0.kind > $1.kind }
    }
}
