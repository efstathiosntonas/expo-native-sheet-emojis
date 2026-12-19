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

        var best = keywordScore(keywords, query: query)
        if best < 50, name.contains(query) { best = 50 }
        if best < 80 { best = max(best, keywordScore(localizedKeywords(), query: query)) }
        return best
    }

    private static func keywordScore(_ keywords: [String], query: String) -> Int {
        var best = 0
        for keyword in keywords {
            if keyword == query { return 80 }
            if best < 70, startsWord(keyword, query: query) {
                best = 70
            } else if best < 30, keyword.contains(query) {
                best = 30
            }
        }
        return best
    }

    private static func startsWord(_ text: String, query: String) -> Bool {
        var searchStart = text.startIndex
        while searchStart < text.endIndex, let found = text.range(of: query, range: searchStart..<text.endIndex) {
            if found.lowerBound == text.startIndex { return true }
            let previous = text[text.index(before: found.lowerBound)]
            if !previous.isLetter && !previous.isNumber { return true }
            searchStart = text.index(after: found.lowerBound)
        }
        return false
    }
}
