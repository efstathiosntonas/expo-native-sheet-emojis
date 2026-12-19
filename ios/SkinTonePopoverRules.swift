import Foundation

enum SkinTonePopoverRules {
    static func dismissesOnScroll(voiceOverRunning: Bool, userScrolling: Bool) -> Bool {
        !voiceOverRunning || userScrolling
    }

    static func selectedIndex(savedTone: String?, modifiers: [String]) -> Int {
        guard let savedTone, let index = modifiers.firstIndex(of: savedTone) else { return 0 }
        return index + 1
    }
}
