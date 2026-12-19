package expo.community.modules.emojisheet

// Only header positions are searched, regardless of the number of emoji rows.
internal fun List<Int>.categoryIndexAt(position: Int): Int = indexOfLast { it <= position }

internal class StickyHeaderBounds {
    private var bottom = 0

    fun clear() {
        bottom = 0
    }

    // The following header pushes the current one up. Hit testing uses only the
    // portion still visible, with the bottom edge belonging to the next view.
    fun update(height: Int, nextTop: Int?): Int {
        bottom = minOf(height, nextTop ?: height)
        return bottom - height
    }

    fun contains(y: Float): Boolean = y >= 0f && y < bottom
}
