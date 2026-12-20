package expo.community.modules.emojisheet

import android.util.DisplayMetrics
import android.util.TypedValue
import kotlin.math.ceil

internal object EmojiGridMetrics {
    const val MIN_CELL_HEIGHT_DP = 48f
    const val MIN_TONE_CELL_DP = 44f
    const val TONE_GLYPH_SP = 28f
    private const val CELL_HEIGHT_RATIO = 1.5f

    fun cellSizePx(glyphPx: Float, minimumPx: Float): Int =
        maxOf(minimumPx, ceil(glyphPx * CELL_HEIGHT_RATIO)).toInt()

    fun glyphPx(sizeSp: Float, metrics: DisplayMetrics): Float =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, sizeSp, metrics)

    fun emojiCellPx(emojiSize: Float, metrics: DisplayMetrics): Int =
        cellSizePx(glyphPx(emojiSize, metrics), MIN_CELL_HEIGHT_DP * metrics.density)

    fun toneCellPx(metrics: DisplayMetrics): Int =
        cellSizePx(glyphPx(TONE_GLYPH_SP, metrics), MIN_TONE_CELL_DP * metrics.density)
}
