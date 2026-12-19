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
}
