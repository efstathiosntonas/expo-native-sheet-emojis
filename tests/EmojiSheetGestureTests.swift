import Foundation

// swiftc ios/EmojiSheetGestures.swift tests/EmojiSheetGestureTests.swift -o .gesture-tests && ./.gesture-tests
@main
struct EmojiSheetGestureTests {
    static func main() {
        lockedDismissalStillAllowsExpansion()
        handleTravelUsesVisibleSeparation()
        declinedPullCanReverseAndExpand()
        capturedPullReleasesOrCancelsOnce()
        detentsHonorSnapPointFractions()
        gridPullReleaseMatchesAndroidCutoffs()
    }

    static func detentsHonorSnapPointFractions() {
        func height(_ detent: EmojiSheetDetent, _ medium: CGFloat, _ large: CGFloat, full: CGFloat, available: CGFloat? = nil)
            -> CGFloat {
            detent.visibleHeight(
                mediumRatio: medium, largeRatio: large, fullHeight: full, availableHeight: available ?? full
            )
        }

        precondition(height(.medium, 0.25, 1, full: 785) == 196.25)
        precondition(height(.large, 0.25, 1, full: 785) == 785)
        precondition(height(.medium, 0.5, 1, full: 639) == 319.5)
        precondition(height(.medium, 0.5, 1, full: 385) == 192.5)
        precondition(height(.large, 0.5, 1, full: 385) == 385)
        precondition(height(.large, 0.6, 0.4, full: 1000) == 600)
        precondition(height(.medium, 0.5, 1, full: 800, available: 300) == 300)
        precondition(height(.large, 0.5, 1, full: 800, available: 300) == 300)
        precondition(height(.medium, 0.5, 1, full: 800, available: -10) == 0)
    }

    static func gridPullReleaseMatchesAndroidCutoffs() {
        precondition(!EmojiGridPullRelease.dismisses(distance: 399, velocity: 1399, sheetHeight: 800))
        precondition(EmojiGridPullRelease.dismisses(distance: 400, velocity: 0, sheetHeight: 800))
        precondition(EmojiGridPullRelease.dismisses(distance: 10, velocity: 1400, sheetHeight: 800))
        precondition(!EmojiGridPullRelease.dismisses(distance: 336, velocity: 0, sheetHeight: 800))
        precondition(EmojiGridPullRelease.dismisses(distance: 1, velocity: 0, sheetHeight: 0))
        precondition(!EmojiGridPullRelease.dismisses(distance: 0, velocity: 0, sheetHeight: 0))
    }

    static func lockedDismissalStillAllowsExpansion() {
        var drag = EmojiGridDrag()
        let canPull = EmojiSheetDetent.medium.acceptsGridPull(gestureEnabled: false)
        precondition(!canPull)
        precondition(drag.update(translationY: -3, atTop: false, canPull: canPull) == .expand)
        precondition(!EmojiSheetDetent.large.acceptsGridPull(gestureEnabled: false))
        precondition(EmojiSheetDetent.medium.target(
            deltaY: -72, velocityY: 0, separation: 400, gestureEnabled: false
        ) == .large)
        precondition(EmojiSheetDetent.medium.target(
            deltaY: 140, velocityY: 1500, separation: 400, gestureEnabled: false
        ) == .medium)
    }

    static func handleTravelUsesVisibleSeparation() {
        func target(_ from: EmojiSheetDetent, _ distance: CGFloat, _ gap: CGFloat, velocity: CGFloat = 0)
            -> EmojiSheetDetent? {
            from.target(deltaY: distance, velocityY: velocity, separation: gap, gestureEnabled: true)
        }

        precondition(target(.medium, -40, 40) == .large)
        precondition(target(.large, 40, 40) == .medium)
        precondition(target(.medium, -39, 40) == .medium)
        precondition(target(.large, 39, 40) == .large)
        precondition(target(.medium, 0, 0) == .medium)
        precondition(target(.large, 0, 0) == .large)
        precondition(target(.medium, -71, 400) == .medium)
        precondition(target(.medium, -72, 400) == .large)
        precondition(target(.large, 72, 400) == .medium)
        precondition(target(.medium, -3, 400, velocity: -400) == .large)
        precondition(target(.large, 3, 400, velocity: 700) == .medium)
        precondition(target(.large, 160, 40) == .medium)
        precondition(target(.large, 161, 40) == nil)
        precondition(target(.large, 10, 0, velocity: 1201) == nil)
    }

    static func declinedPullCanReverseAndExpand() {
        var drag = EmojiGridDrag()
        let canPull = EmojiSheetDetent.medium.acceptsGridPull(gestureEnabled: true)
        precondition(drag.update(translationY: 48, atTop: true, canPull: canPull) == nil)
        precondition(drag.update(translationY: 45, atTop: true, canPull: canPull) == .expand)
        precondition(drag.update(translationY: 40, atTop: true, canPull: true) == nil)
        precondition(drag.end(translationY: 40, velocityY: 1500, cancelled: false) == nil)
    }

    static func capturedPullReleasesOrCancelsOnce() {
        var drag = EmojiGridDrag()
        let canPull = EmojiSheetDetent.large.acceptsGridPull(gestureEnabled: true)
        precondition(drag.update(translationY: 40, atTop: false, canPull: canPull) == nil)
        precondition(drag.update(translationY: 48, atTop: true, canPull: canPull) == .pull(0))
        precondition(drag.update(translationY: 60, atTop: true, canPull: canPull) == .pull(12))
        var reversed = drag
        precondition(reversed.update(translationY: 44, atTop: true, canPull: canPull) == .cancel)
        precondition(reversed.update(translationY: 41, atTop: true, canPull: canPull) == nil)
        precondition(reversed.end(translationY: 40, velocityY: 1500, cancelled: false) == nil)
        var interrupted = drag
        precondition(interrupted.end(translationY: 80, velocityY: 1500, cancelled: true) == .cancel)
        precondition(interrupted.end(translationY: 80, velocityY: 1500, cancelled: false) == nil)
        precondition(drag.end(translationY: 80, velocityY: 1500, cancelled: false)
            == .release(distance: 32, velocity: 1500))
    }
}
