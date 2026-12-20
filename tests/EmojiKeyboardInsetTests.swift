import CoreGraphics

@main
struct EmojiKeyboardInsetTests {
    static func main() {
        let keyboardInWindow = CGRect(x: 0, y: 843, width: 820, height: 337)
        func inset(gridTop: CGFloat, gridBottom: CGFloat = 1136, system: CGFloat = 0, spacing: CGFloat = 0) -> CGFloat {
            EmojiKeyboardInset.gridBottomInset(
                keyboardFrame: keyboardInWindow.offsetBy(dx: 0, dy: -gridTop),
                gridBounds: CGRect(x: 0, y: 0, width: 820, height: gridBottom - gridTop),
                systemBottomInset: system,
                spacing: spacing
            )
        }
        precondition(inset(gridTop: 732) == 293)
        precondition(inset(gridTop: 732, spacing: 16) == 309)
        precondition(inset(gridTop: 660, gridBottom: 1064, spacing: 16) == 237)
        precondition(inset(gridTop: 732, gridBottom: 1208, spacing: 16) == 353)
        precondition(inset(gridTop: 732, system: 20, spacing: 16) == 289)
        precondition(inset(gridTop: 732, system: 293, spacing: 16) == 16)
        precondition(inset(gridTop: 732, system: 365, spacing: 16) == 0)
        precondition(inset(gridTop: 732, system: -40, spacing: 16) == 309)
        precondition(inset(gridTop: 400, gridBottom: 843, spacing: 16) == 0)
        precondition(inset(gridTop: 400, gridBottom: 844, spacing: 16) == 17)
        precondition(EmojiKeyboardInset.gridBottomInset(
            keyboardFrame: .null,
            gridBounds: CGRect(x: 0, y: 0, width: 820, height: 404),
            systemBottomInset: 0,
            spacing: 16
        ) == 0)
    }
}
