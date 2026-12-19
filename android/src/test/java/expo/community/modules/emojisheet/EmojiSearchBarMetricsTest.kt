package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class EmojiSearchBarMetricsTest {
    private val fontScales = listOf(0.85f, 1f, 1.15f, 1.3f, 1.5f, 1.8f, 2f)

    @Test
    fun defaultFontScaleKeepsTheOriginalSizes() {
        for (density in listOf(1f, 2f, 2.625f, 3f, 3.5f)) {
            val textPx = EmojiSearchBarMetrics.TEXT_SP * density
            val glyphPx = EmojiSearchBarMetrics.CLEAR_GLYPH_SP * density
            assertEquals("density $density", (40 * density).toInt(), EmojiSearchBarMetrics.barHeightPx(textPx, density))
            assertEquals("density $density", (18 * density).toInt(), EmojiSearchBarMetrics.clearSizePx(glyphPx, density))
        }
    }

    @Test
    fun largeFontScalesGrowTheBarAndClearButton() {
        val density = 2.625f
        assertEquals(153, EmojiSearchBarMetrics.barHeightPx(EmojiSearchBarMetrics.TEXT_SP * density * 2f, density))
        assertEquals(92, EmojiSearchBarMetrics.clearSizePx(EmojiSearchBarMetrics.CLEAR_GLYPH_SP * density * 2f, density))
        assertEquals(60, EmojiSearchBarMetrics.clearSizePx(EmojiSearchBarMetrics.CLEAR_GLYPH_SP * density * 1.3f, density))
    }

    @Test
    fun nothingClipsAcrossSupportedFontScales() {
        for (density in listOf(2f, 2.625f, 3f)) {
            for (fontScale in fontScales) {
                val label = "density $density fontScale $fontScale"
                val textPx = EmojiSearchBarMetrics.TEXT_SP * density * fontScale
                val glyphPx = EmojiSearchBarMetrics.CLEAR_GLYPH_SP * density * fontScale
                val bar = EmojiSearchBarMetrics.barHeightPx(textPx, density)
                val clear = EmojiSearchBarMetrics.clearSizePx(glyphPx, density)
                assertTrue(label, bar >= textPx * EmojiSearchBarMetrics.TEXT_LINE_RATIO + 2 * EmojiSearchBarMetrics.VERTICAL_INSET_DP * density)
                assertTrue(label, bar >= EmojiSearchBarMetrics.MIN_BAR_HEIGHT_DP * density - 1)
                assertTrue(label, clear >= glyphPx * EmojiSearchBarMetrics.CLEAR_LINE_RATIO)
                assertTrue(label, clear >= EmojiSearchBarMetrics.MIN_CLEAR_SIZE_DP * density - 1)
                assertTrue(label, clear <= bar)
            }
        }
    }
}
