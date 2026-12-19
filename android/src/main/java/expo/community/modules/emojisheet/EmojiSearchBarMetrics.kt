package expo.community.modules.emojisheet

import kotlin.math.ceil

internal object EmojiSearchBarMetrics {
    const val TEXT_SP = 15f
    const val CLEAR_GLYPH_SP = 14f
    const val MIN_BAR_HEIGHT_DP = 40f
    const val MIN_CLEAR_SIZE_DP = 18f
    const val VERTICAL_INSET_DP = 8f
    const val TEXT_LINE_RATIO = 1.4f
    const val CLEAR_LINE_RATIO = 1.25f

    fun barHeightPx(textPx: Float, density: Float): Int =
        maxOf(MIN_BAR_HEIGHT_DP * density, ceil(textPx * TEXT_LINE_RATIO + 2 * VERTICAL_INSET_DP * density)).toInt()

    fun clearSizePx(glyphPx: Float, density: Float): Int =
        maxOf(MIN_CLEAR_SIZE_DP * density, ceil(glyphPx * CLEAR_LINE_RATIO)).toInt()
}
