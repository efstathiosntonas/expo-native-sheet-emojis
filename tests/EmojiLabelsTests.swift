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

        precondition(EmojiLabels.accessibility("dismissSheet", strings: [:]) == "Dismiss emoji sheet")
        precondition(EmojiLabels.accessibility("dismissSheetHint", strings: [:]) == "Double-tap to dismiss.")
        precondition(EmojiLabels.accessibility("skinToneHint", strings: [:]) == "Hold to select skin tone")
        precondition(EmojiLabels.accessibility("clearSearch", strings: [:]) == "Clear search")
        let french = [
            "dismissSheet": "Fermer le sélecteur",
            "skinToneHint": "Maintenir pour choisir le teint",
            "skinToneDark": "Teint foncé",
        ]
        precondition(EmojiLabels.accessibility("dismissSheet", strings: french) == "Fermer le sélecteur")
        precondition(EmojiLabels.accessibility("skinToneHint", strings: french) == "Maintenir pour choisir le teint")
        precondition(EmojiLabels.accessibility("skinToneDark", strings: french) == "Teint foncé")
        precondition(EmojiLabels.accessibility("clearSearch", strings: french) == "Clear search")
        for blank in ["", " \n\t", "\u{00a0}"] {
            precondition(EmojiLabels.accessibility("clearSearch", strings: ["clearSearch": blank]) == "Clear search")
        }
        precondition(EmojiLabels.skinToneKeys.count == 6)
        precondition(Set(EmojiLabels.skinToneKeys).count == 6)
        let toneLabels = EmojiLabels.skinToneKeys.map { EmojiLabels.accessibility($0, strings: [:]) }
        precondition(toneLabels == [
            "Default skin tone",
            "Light skin tone",
            "Medium-light skin tone",
            "Medium skin tone",
            "Medium-dark skin tone",
            "Dark skin tone",
        ])
    }
}
