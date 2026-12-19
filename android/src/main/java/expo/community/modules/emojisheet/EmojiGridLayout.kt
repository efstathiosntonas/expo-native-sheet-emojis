package expo.community.modules.emojisheet

// Only header positions are searched, regardless of the number of emoji rows.
internal fun List<Int>.categoryIndexAt(position: Int): Int = indexOfLast { it <= position }

// A full reload can leave the same positions visible without dispatching onScrolled.
// The most recent request owns the next layout, including an explicit tab jump.
internal class GridCategorySync(private val syncVisibleCategory: () -> Unit) {
    private enum class Pending { REBUILD, TAB_SCROLL }
    private var pending: Pending? = null

    fun onRebuild() {
        pending = Pending.REBUILD
    }

    fun onTabScroll() {
        pending = Pending.TAB_SCROLL
    }

    fun onScrolled() {
        if (pending == null) syncVisibleCategory()
    }

    fun onLayout() {
        val request = pending
        pending = null
        if (request == Pending.REBUILD) syncVisibleCategory()
    }
}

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
