package expo.community.modules.emojisheet

internal object EmojiRecents {
    const val PREFS = "emoji_sheet_frequently_used"
    private const val TIME_SUFFIX = "_time"
    private const val LEGACY_COUNT_SUFFIX = "_count"

    const val MINIMUM_RETAINED_COUNT = 200

    fun timeKey(id: String) = id + TIME_SUFFIX

    fun retainedCount(pickers: Iterable<Pair<Int, Int>>): Int =
        pickers.fold(MINIMUM_RETAINED_COUNT) { kept, (limit, excluded) ->
            val total = limit.coerceAtLeast(0).toLong() + excluded.coerceAtLeast(0).toLong()
            maxOf(kept, total.coerceAtMost(Int.MAX_VALUE.toLong()).toInt())
        }

    fun keysToPrune(history: Map<String, *>, keep: Int): List<String> =
        orderedIds(history).drop(keep.coerceAtLeast(0)).flatMap { id ->
            listOf(timeKey(id), id + LEGACY_COUNT_SUFFIX, id + "_day").filter { it in history }
        }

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
