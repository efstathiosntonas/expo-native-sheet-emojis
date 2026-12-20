import Foundation

enum PickerInputs {
    static func columns(_ value: Int? = nil) -> Int {
        guard let value, (1...100).contains(value) else { return 7 }
        return value
    }

    static func emojiSize(_ value: CGFloat? = nil) -> CGFloat {
        guard let value, value.isFinite, value > 0 else { return 32 }
        return value
    }

    static func recentLimit(_ value: Int? = nil) -> Int {
        max(0, value ?? 30)
    }

    static func showSearch(_ value: Bool? = nil) -> Bool {
        value ?? true
    }

    static func showRecents(_ value: Bool? = nil) -> Bool {
        value ?? true
    }

    static func enableSkinTones(_ value: Bool? = nil) -> Bool {
        value ?? true
    }

    static func enableHaptics(_ value: Bool? = nil) -> Bool {
        value ?? true
    }

    static func gestureEnabled(_ value: Bool? = nil) -> Bool {
        value ?? true
    }

    static func enableAnimations(_ value: Bool? = nil) -> Bool {
        value ?? false
    }

    static func categoryBarPosition(_ value: String? = nil) -> String {
        value ?? "top"
    }
}
