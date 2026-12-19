package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class EmojiGridMetricsTest {
    @Test
    fun defaultEmojiSizeKeepsTheStandardCell() {
        assertEquals(48f, EmojiGridMetrics.cellHeightDp(32f), 0f)
        assertEquals(48f, EmojiGridMetrics.cellHeightDp(12f), 0f)
        assertEquals(126, EmojiGridMetrics.cellHeightPx(32f, 2.625f))
    }

    @Test
    fun largerEmojiSizesGrowTheCell() {
        assertEquals(66f, EmojiGridMetrics.cellHeightDp(44f), 0f)
        assertEquals(96f, EmojiGridMetrics.cellHeightDp(64f), 0f)
        assertEquals(50f, EmojiGridMetrics.cellHeightDp(33.1f), 0f)
        for (size in listOf(1f, 20f, 32f, 40f, 44f, 50f, 72f, 120f)) {
            assertTrue(EmojiGridMetrics.cellHeightDp(size) >= size * 1.5f)
        }
    }
}
