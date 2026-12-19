import Foundation

enum EmojiSearch {
    static func normalize(_ text: String) -> String {
        text
            .precomposedStringWithCompatibilityMapping
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    static func normalizedKeywords(_ keywords: [String]) -> [String] {
        Array(Set(keywords.map(normalize).filter { !$0.isEmpty }))
    }

    static func localizedKeywords(for emoji: String, in dict: [String: [String]]) -> [String] {
        if let keywords = dict[emoji] { return keywords }
        let stripped = String(emoji.unicodeScalars.filter { $0.value != 0xFE0E && $0.value != 0xFE0F })
        if stripped != emoji, let keywords = dict[stripped] { return keywords }
        return []
    }

    static func score(name: String, keywords: [String], localizedKeywords: @autoclosure () -> [String], query: String) -> Int {
        guard !query.isEmpty else { return 0 }
        if name == query { return 100 }
        if name.hasPrefix(query) { return 90 }

        var best = 0
        for keyword in keywords {
            if keyword == query { return 80 }
            if keyword.hasPrefix(query) {
                best = 70
            } else if best < 30, keyword.contains(query) {
                best = 30
            }
        }
        if best < 50, name.contains(query) { best = 50 }
        if best > 0 { return best }

        return localizedKeywords().contains { $0.contains(query) } ? 10 : 0
    }
}
