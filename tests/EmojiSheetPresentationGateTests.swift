@main
struct EmojiSheetPresentationGateTests {
    static func main() {
        for closing in [false, true] {
            for attached in [false, true] {
                precondition(EmojiSheetPresentationGate.decide(hasCurrent: false, isClosing: closing, isAttached: attached) == .present)
            }
        }
        precondition(EmojiSheetPresentationGate.decide(hasCurrent: true, isClosing: false, isAttached: true) == .reject)
        precondition(EmojiSheetPresentationGate.decide(hasCurrent: true, isClosing: true, isAttached: true) == .replace)
        precondition(EmojiSheetPresentationGate.decide(hasCurrent: true, isClosing: false, isAttached: false) == .replace)
        precondition(EmojiSheetPresentationGate.decide(hasCurrent: true, isClosing: true, isAttached: false) == .replace)

        precondition(EmojiSheetPresentationGate.isStale(ownerAlive: true, ownedByCaller: false, callerIsDestroyed: false))
        precondition(!EmojiSheetPresentationGate.isStale(ownerAlive: true, ownedByCaller: true, callerIsDestroyed: false))
        precondition(EmojiSheetPresentationGate.isStale(ownerAlive: true, ownedByCaller: true, callerIsDestroyed: true))
        precondition(!EmojiSheetPresentationGate.isStale(ownerAlive: true, ownedByCaller: false, callerIsDestroyed: true))
        for owned in [false, true] {
            for destroyed in [false, true] {
                precondition(EmojiSheetPresentationGate.isStale(ownerAlive: false, ownedByCaller: owned, callerIsDestroyed: destroyed))
            }
        }
    }
}
