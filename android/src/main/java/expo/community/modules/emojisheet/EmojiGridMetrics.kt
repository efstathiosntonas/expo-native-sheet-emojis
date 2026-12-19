package expo.community.modules.emojisheet

import kotlin.math.ceil

internal object EmojiGridMetrics {
    const val MIN_CELL_HEIGHT_DP = 48f
    private const val CELL_HEIGHT_RATIO = 1.5f

    fun cellHeightDp(emojiSize: Float): Float = maxOf(MIN_CELL_HEIGHT_DP, ceil(emojiSize * CELL_HEIGHT_RATIO))

    fun cellHeightPx(emojiSize: Float, density: Float): Int = (cellHeightDp(emojiSize) * density).toInt()
}
