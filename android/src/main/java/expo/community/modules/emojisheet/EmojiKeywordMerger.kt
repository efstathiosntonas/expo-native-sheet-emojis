package expo.community.modules.emojisheet

internal class EmojiKeywordMerger(private val normalize: (String) -> String) {
    private val normalized = HashMap<String, String>()
    private val merged = LinkedHashMap<String, LinkedHashSet<String>>()

    fun add(emoji: String, keyword: String) {
        val value = normalized.getOrPut(keyword) { normalize(keyword) }
        if (value.isNotBlank()) merged.getOrPut(emoji) { LinkedHashSet() }.add(value)
    }

    fun result(): Map<String, List<String>> = merged.mapValues { it.value.toList() }
}
