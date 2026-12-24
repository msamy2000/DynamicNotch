import CoreGraphics
import Foundation
#if canImport(AppKit)
import AppKit
#endif

public struct NotchMetrics: Equatable, Sendable {
    public let notchRect: CGRect
    public let hasHardwareNotch: Bool
    public let screenFrame: CGRect

    public init(notchRect: CGRect, hasHardwareNotch: Bool, screenFrame: CGRect) {
        self.notchRect = notchRect
        self.hasHardwareNotch = hasHardwareNotch
        self.screenFrame = screenFrame
    }

    public var collapsedSize: CGSize {
        CGSize(width: notchRect.width, height: notchRect.height)
    }

    public func wingSize(wingWidth: CGFloat = 56) -> CGSize {
        CGSize(width: notchRect.width + (wingWidth * 2), height: notchRect.height)
    }

    public func expandedSize(width: CGFloat = 420, height: CGFloat = 156) -> CGSize {
        CGSize(width: max(width, notchRect.width + 120), height: max(height, notchRect.height + 80))
    }

    public func hairlineRect(forWidth width: CGFloat, progress: Double) -> CGRect {
        let clamped = min(max(progress, 0.0), 1.0)
        return CGRect(x: 0, y: 0, width: width * clamped, height: 1.5)
    }
}

public enum NotchGeometry {
    public static let defaultNotchWidth: CGFloat = 210
    public static let defaultNotchHeight: CGFloat = 34

    public static func compute(
        screenFrame: CGRect,
        safeAreaTop: CGFloat,
        auxiliaryTopLeft: CGRect?,
        auxiliaryTopRight: CGRect?
    ) -> NotchMetrics {
        if safeAreaTop > 0,
           let left = auxiliaryTopLeft,
           let right = auxiliaryTopRight,
           right.minX > left.maxX
        {
            let notchWidth = max(120, right.minX - left.maxX)
            let notchHeight = safeAreaTop
            let notchX = left.maxX
            let notchY = screenFrame.maxY - notchHeight
            return NotchMetrics(
                notchRect: CGRect(x: notchX, y: notchY, width: notchWidth, height: notchHeight),
                hasHardwareNotch: true,
                screenFrame: screenFrame
            )
        }

        // Fallback for non-notched displays: centered top pill
        let notchX = screenFrame.midX - (defaultNotchWidth / 2)
        let notchY = screenFrame.maxY - defaultNotchHeight
        return NotchMetrics(
            notchRect: CGRect(x: notchX, y: notchY, width: defaultNotchWidth, height: defaultNotchHeight),
            hasHardwareNotch: false,
            screenFrame: screenFrame
        )
    }

    #if canImport(AppKit)
    @MainActor
    public static func builtInScreen() -> NSScreen? {
        if let notched = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            return notched
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    @MainActor
    public static func metrics(for screen: NSScreen?) -> NotchMetrics {
        guard let screen else {
            return compute(
                screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
                safeAreaTop: 0,
                auxiliaryTopLeft: nil,
                auxiliaryTopRight: nil
            )
        }
        return compute(
            screenFrame: screen.frame,
            safeAreaTop: screen.safeAreaInsets.top,
            auxiliaryTopLeft: screen.auxiliaryTopLeftArea,
            auxiliaryTopRight: screen.auxiliaryTopRightArea
        )
    }
    #endif
}
