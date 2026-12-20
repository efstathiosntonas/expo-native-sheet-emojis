enum EmojiSheetPresentationGate: Equatable {
    case present
    case replace
    case reject

    static func decide(hasCurrent: Bool, isClosing: Bool, isAttached: Bool) -> EmojiSheetPresentationGate {
        guard hasCurrent else { return .present }
        return isClosing || !isAttached ? .replace : .reject
    }

    static func isStale(ownerAlive: Bool, ownedByCaller: Bool, callerIsDestroyed: Bool) -> Bool {
        !ownerAlive || ownedByCaller == callerIsDestroyed
    }
}
