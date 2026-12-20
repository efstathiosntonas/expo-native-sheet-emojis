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

        var best = keywordScore(keywords, query)
        if (best < 50 && name.contains(query)) best = 50
        if (best < 80) best = maxOf(best, keywordScore(localizedKeywords(), query))
        return best
    }

    private fun keywordScore(keywords: List<String>, query: String): Int {
        var best = 0
        for (keyword in keywords) {
            if (keyword == query) return 80
            if (best < 70 && startsWord(keyword, query)) {
                best = 70
            } else if (best < 30 && keyword.contains(query)) {
                best = 30
            }
        }
        return best
    }

    private fun startsWord(text: String, query: String): Boolean {
        var index = text.indexOf(query)
        while (index >= 0) {
            if (index == 0 || !text[index - 1].isLetterOrDigit()) return true
            index = text.indexOf(query, index + 1)
        }
        return false
    }
}
