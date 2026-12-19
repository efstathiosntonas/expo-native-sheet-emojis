package expo.community.modules.emojisheet

internal object EmojiSearch {
    fun localizedKeywords(emoji: String, keywords: Map<String, List<String>>): List<String> =
        keywords[emoji]
            ?: keywords[emoji.filter { it.code != 0xFE0E && it.code != 0xFE0F }]
            ?: emptyList()

    fun score(name: String, keywords: List<String>, query: String, localizedKeywords: () -> List<String>): Int {
        if (query.isEmpty()) return 0
        if (name == query) return 100
        if (name.startsWith(query)) return 90

        var best = 0
        for (keyword in keywords) {
            if (keyword == query) return 80
            if (keyword.startsWith(query)) {
                best = 70
            } else if (best < 30 && keyword.contains(query)) {
                best = 30
            }
        }
        if (best < 50 && name.contains(query)) best = 50
        if (best > 0) return best

        return if (localizedKeywords().any { it.contains(query) }) 10 else 0
    }
}
