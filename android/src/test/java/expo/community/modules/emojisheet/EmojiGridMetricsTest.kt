package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class EmojiGridMetricsTest {
    private fun rowDp(emojiSizeDp: Float): Int =
        EmojiGridMetrics.cellSizePx(emojiSizeDp, EmojiGridMetrics.MIN_CELL_HEIGHT_DP)

    @Test
    fun defaultEmojiSizeKeepsTheStandardCell() {
        assertEquals(48, rowDp(32f))
        assertEquals(48, rowDp(12f))
        assertEquals(126, EmojiGridMetrics.cellSizePx(32f * 2.625f, 48f * 2.625f))
    }

    @Test
    fun largerEmojiSizesGrowTheCell() {
        assertEquals(66, rowDp(44f))
        assertEquals(96, rowDp(64f))
        assertEquals(50, rowDp(33.1f))
        for (size in listOf(1f, 20f, 32f, 40f, 44f, 50f, 72f, 120f)) {
            assertTrue(rowDp(size) >= size * 1.5f)
        }
    }

    @Test
    fun rowsGrowWithTheScaledGlyphAtLargeFontScales() {
        val density = 2.625f
        val minimum = EmojiGridMetrics.MIN_CELL_HEIGHT_DP * density
        assertEquals(164, EmojiGridMetrics.cellSizePx(32f * density * 1.3f, minimum))
        assertEquals(252, EmojiGridMetrics.cellSizePx(32f * density * 2f, minimum))
        for (fontScale in listOf(0.85f, 1f, 1.15f, 1.3f, 1.5f, 1.8f, 2f)) {
            val glyph = 32f * density * fontScale
            val cell = EmojiGridMetrics.cellSizePx(glyph, minimum)
            assertTrue("fontScale $fontScale", cell >= glyph * 1.5f)
            assertTrue("fontScale $fontScale", cell >= minimum)
        }
    }

    @Test
    fun skinToneCellsKeepTheirMinimumAndFitScaledGlyphs() {
        val density = 3f
        val minimum = EmojiGridMetrics.MIN_TONE_CELL_DP * density
        val glyph = EmojiGridMetrics.TONE_GLYPH_SP * density
        assertEquals(132, EmojiGridMetrics.cellSizePx(glyph, minimum))
        assertEquals(252, EmojiGridMetrics.cellSizePx(glyph * 2f, minimum))
        for (fontScale in listOf(1f, 1.3f, 1.5f, 2f)) {
            assertTrue("fontScale $fontScale", EmojiGridMetrics.cellSizePx(glyph * fontScale, minimum) >= glyph * fontScale * 1.5f)
        }
    }
}
