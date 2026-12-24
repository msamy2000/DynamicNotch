import CoreGraphics
import Testing
@testable import DynamicNotch

@Suite("NotchGeometry Tests")
struct NotchGeometryTests {
    @Test("Computes hardware notch rect from safeAreaInsets and auxiliary areas")
    func hardwareNotchComputation() {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let left = CGRect(x: 0, y: 945, width: 650, height: 37)
        let right = CGRect(x: 862, y: 945, width: 650, height: 37)

        let metrics = NotchGeometry.compute(
            screenFrame: screen,
            safeAreaTop: 37,
            auxiliaryTopLeft: left,
            auxiliaryTopRight: right
        )

        #expect(metrics.hasHardwareNotch == true)
        #expect(metrics.notchRect.width == 212)
        #expect(metrics.notchRect.height == 37)
        #expect(metrics.notchRect.minX == 650)
        #expect(metrics.notchRect.maxY == 982)
    }

    @Test("Falls back to centered pill on non-notched display")
    func nonNotchedFallback() {
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let metrics = NotchGeometry.compute(
            screenFrame: screen,
            safeAreaTop: 0,
            auxiliaryTopLeft: nil,
            auxiliaryTopRight: nil
        )

        #expect(metrics.hasHardwareNotch == false)
        #expect(metrics.notchRect.width == NotchGeometry.defaultNotchWidth)
        #expect(metrics.notchRect.midX == 960)
    }

    @Test("Hairline rect clamps progress between 0 and 1 with 1.5pt height")
    func hairlineProgressClamping() {
        let metrics = NotchGeometry.compute(
            screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            safeAreaTop: 0,
            auxiliaryTopLeft: nil,
            auxiliaryTopRight: nil
        )
        let rNeg = metrics.hairlineRect(forWidth: 200, progress: -0.5)
        #expect(rNeg.width == 0)
        #expect(rNeg.height == 1.5)

        let rHalf = metrics.hairlineRect(forWidth: 200, progress: 0.5)
        #expect(rHalf.width == 100)

        let rOver = metrics.hairlineRect(forWidth: 200, progress: 1.8)
        #expect(rOver.width == 200)
    }
}
