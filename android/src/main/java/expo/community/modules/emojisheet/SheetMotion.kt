package expo.community.modules.emojisheet

internal object GridPullRelease {
    const val DISTANCE_RATIO = 0.5f
    const val VELOCITY = 1400f

    fun dismisses(distance: Float, velocity: Float, sheetHeight: Float, density: Float): Boolean {
        val scale = if (density > 0f) density else 1f
        return distance >= maxOf(sheetHeight * DISTANCE_RATIO, scale) || velocity >= VELOCITY * scale
    }
}

internal data class SheetBottomInset(val padding: Int, val lift: Int) {
    companion object {
        fun resolve(
            sheetTop: Int,
            expandedTop: Int,
            contentBottom: Int,
            visibleBottom: Int,
            contentHeight: Int,
            moving: Boolean
        ): SheetBottomInset {
            fun clip(top: Int) = (top + contentBottom - visibleBottom).coerceIn(0, maxOf(contentHeight, 0))
            val current = clip(sheetTop)
            if (!moving) return SheetBottomInset(current, 0)
            val padding = clip(minOf(sheetTop, expandedTop))
            return SheetBottomInset(padding, current - padding)
        }
    }
}
