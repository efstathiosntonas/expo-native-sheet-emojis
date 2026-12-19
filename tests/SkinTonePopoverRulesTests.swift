@main
enum SkinTonePopoverRulesTests {
    static func main() {
        precondition(SkinTonePopoverRules.dismissesOnScroll(voiceOverRunning: false, userScrolling: false))
        precondition(SkinTonePopoverRules.dismissesOnScroll(voiceOverRunning: false, userScrolling: true))
        precondition(SkinTonePopoverRules.dismissesOnScroll(voiceOverRunning: true, userScrolling: true))
        precondition(!SkinTonePopoverRules.dismissesOnScroll(voiceOverRunning: true, userScrolling: false))

        let modifiers = ["\u{1F3FB}", "\u{1F3FC}", "\u{1F3FD}", "\u{1F3FE}", "\u{1F3FF}"]
        precondition(SkinTonePopoverRules.selectedIndex(savedTone: nil, modifiers: modifiers) == 0)
        precondition(SkinTonePopoverRules.selectedIndex(savedTone: "\u{1F3FB}", modifiers: modifiers) == 1)
        precondition(SkinTonePopoverRules.selectedIndex(savedTone: "\u{1F3FD}", modifiers: modifiers) == 3)
        precondition(SkinTonePopoverRules.selectedIndex(savedTone: "\u{1F3FF}", modifiers: modifiers) == 5)
        precondition(SkinTonePopoverRules.selectedIndex(savedTone: "x", modifiers: modifiers) == 0)
    }
}
