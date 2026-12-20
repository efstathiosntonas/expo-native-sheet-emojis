import Foundation

enum EmojiSheetDetent {
    case medium, large

    func acceptsGridPull(gestureEnabled: Bool) -> Bool {
        gestureEnabled && self == .large
    }

    func visibleHeight(
        mediumRatio: CGFloat,
        largeRatio: CGFloat,
        fullHeight: CGFloat,
        availableHeight: CGFloat
    ) -> CGFloat {
        let ratio = self == .large ? max(mediumRatio, largeRatio) : mediumRatio
        return max(0, min(availableHeight, fullHeight * ratio))
    }

    // A nil target requests dismissal.
    func target(deltaY: CGFloat, velocityY: CGFloat, separation: CGFloat, gestureEnabled: Bool) -> Self? {
        let belowMedium = self == .large ? deltaY - separation : deltaY
        if gestureEnabled && (belowMedium > 120 || velocityY > 1200) { return nil }
        guard separation > 0 else { return self }

        let threshold = min(72, separation)
        switch self {
        case .medium:
            return deltaY <= -threshold || velocityY <= -400 ? .large : .medium
        case .large:
            return deltaY >= threshold || velocityY >= 700 ? .medium : .large
        }
    }
}

enum EmojiGridPullRelease {
    static let distanceRatio: CGFloat = 0.5
    static let velocity: CGFloat = 1400

    static func dismisses(distance: CGFloat, velocity: CGFloat, sheetHeight: CGFloat) -> Bool {
        distance >= max(sheetHeight * distanceRatio, 1) || velocity >= Self.velocity
    }
}

struct EmojiGridDrag {
    enum Gesture: Equatable {
        case expand
        case pull(CGFloat)
        case release(distance: CGFloat, velocity: CGFloat)
        case cancel
    }

    private enum Phase {
        case undecided
        case pulling(start: CGFloat)
        case scrolling
    }

    private var phase = Phase.undecided
    private var furthestDown: CGFloat = 0

    mutating func update(translationY: CGFloat, atTop: Bool, canPull: Bool) -> Gesture? {
        switch phase {
        case .undecided:
            // Track finger travel so bouncing or pinning the content offset can't
            // trigger expansion. A rejected pull may still reverse and expand.
            furthestDown = max(furthestDown, translationY)
            if furthestDown - translationY > 2 {
                phase = .scrolling
                return .expand
            }
            guard canPull, atTop, translationY > 32 else { return nil }
            phase = .pulling(start: translationY)
            return .pull(0)
        case .pulling(let start):
            guard canPull, translationY >= start else {
                phase = .scrolling
                return .cancel
            }
            return .pull(translationY - start)
        case .scrolling:
            return nil
        }
    }

    mutating func end(translationY: CGFloat, velocityY: CGFloat, cancelled: Bool) -> Gesture? {
        defer { phase = .scrolling }
        guard case .pulling(let start) = phase else { return nil }
        guard !cancelled, translationY >= start else { return .cancel }
        return .release(distance: translationY - start, velocity: velocityY)
    }
}
