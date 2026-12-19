package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Test

class EmojiRecentsTest {
    private val catalog = mapOf("a" to "A", "b" to "B", "c" to "C")

    @Test
    fun limitAppliesAfterMissingAndExcludedEntriesAreSkipped() {
        val history = mapOf("missing_time" to 40L, "a_time" to 30L, "b_time" to 20L, "c_time" to 10L)
        assertEquals(listOf("B"), EmojiRecents.items(history, catalog, setOf("a"), 1))
        assertEquals(emptyList<String>(), EmojiRecents.items(history, catalog, emptySet(), 0))
    }

    @Test
    fun actualSelectionTimeBeatsLocalMidnightAndUsageCount() {
        val history = mapOf(
            "a_count" to 20, "a_day" to 100L, "a_time" to 200L,
            "b_count" to 1, "b_day" to 90L, "b_time" to 300L,
            EmojiRecents.timeKey("c") to 300L
        )
        assertEquals(listOf("B", "C", "A"), EmojiRecents.items(history, catalog, emptySet(), 10))
    }

    @Test
    fun legacyRecordsSurviveAndReselectionDoesNotDuplicateThem() {
        val history = mutableMapOf<String, Any>("a_count" to 7, "b_count" to 1, "b_day" to 5L)
        assertEquals(listOf("B", "A"), EmojiRecents.items(history, catalog, emptySet(), 10))
        history[EmojiRecents.timeKey("a")] = 10L
        assertEquals(listOf("A", "B"), EmojiRecents.items(history, catalog, emptySet(), 10))
    }
}
