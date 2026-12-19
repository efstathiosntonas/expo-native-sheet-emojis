import CoreGraphics

enum EmojiKeyboardInset {
    static func gridBottomInset(
        keyboardFrame: CGRect, gridBounds: CGRect, systemBottomInset: CGFloat, spacing: CGFloat
    ) -> CGFloat {
        let overlap = gridBounds.intersection(keyboardFrame)
        guard !overlap.isNull, overlap.height > 0 else { return 0 }
        return max(0, overlap.height + spacing - max(0, systemBottomInset))
    }
}
