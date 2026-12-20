// Compile with ios/EmojiLabels.swift. No simulator is required.
@main
enum EmojiLabelsTests {
    static func main() {
        let key = "smileys_emotion"
        for blank in ["", " \n\t", "\u{00a0}"] {
            precondition(EmojiLabels.category(key, names: [key: blank]) == "Smileys & Emotion")
            precondition(EmojiLabels.searchLabel(for: blank) == "Search emoji")
        }
        precondition(EmojiLabels.category("people_body", names: [:]) == "People & Body")
        precondition(EmojiLabels.category("custom_category", names: [:]) == "Custom Category")
        precondition(EmojiLabels.category(key, names: [key: "Sourires"]) == "Sourires")
        precondition(EmojiLabels.searchLabel(for: "Rechercher") == nil)
        precondition(EmojiLabels.searchLabel(for: EmojiLabels.defaultSearchPlaceholder) == nil)
    }
}
