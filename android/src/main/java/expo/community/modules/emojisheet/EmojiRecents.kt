package expo.community.modules.emojisheet

internal object EmojiRecents {
    const val PREFS = "emoji_sheet_frequently_used"
    private const val TIME_SUFFIX = "_time"
    private const val LEGACY_COUNT_SUFFIX = "_count"

    fun timeKey(id: String) = id + TIME_SUFFIX

    fun orderedIds(history: Map<String, *>): List<String> {
        val entries = mutableListOf<Pair<String, Long>>()
        for ((key, value) in history) {
            val id: String
            val timestamp: Long
            when {
                key.endsWith(TIME_SUFFIX) -> {
                    id = key.removeSuffix(TIME_SUFFIX)
                    timestamp = (value as? Number)?.toLong() ?: continue
                }
                key.endsWith(LEGACY_COUNT_SUFFIX) -> {
                    // Older installations discovered records by count, even without a timestamp.
                    id = key.removeSuffix(LEGACY_COUNT_SUFFIX)
                    if (timeKey(id) in history) continue
                    timestamp = (history[id + "_day"] as? Number)?.toLong() ?: 0L
                }
                else -> continue
            }
            entries.add(id to timestamp)
        }
        entries.sortWith(compareByDescending<Pair<String, Long>> { it.second }.thenBy { it.first })
        return entries.map { it.first }
    }

    fun <T : Any> items(
        ids: List<String>,
        catalog: Map<String, T>,
        excluded: Set<String>,
        limit: Int
    ): List<T> {
        if (limit <= 0) return emptyList()
        return ids.asSequence().filterNot { it in excluded }.mapNotNull { catalog[it] }.take(limit).toList()
    }
}
