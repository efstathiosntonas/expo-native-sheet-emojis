package expo.community.modules.emojisheet

import android.graphics.Canvas
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.recyclerview.widget.RecyclerView

class StickyHeaderDecoration(
    private val adapter: EmojiGridAdapter,
    var backgroundColor: Int = 0
) : RecyclerView.ItemDecoration() {

    private var cachedHeaderPosition: Int = RecyclerView.NO_POSITION
    private var cachedHeaderView: View? = null
    private var cachedParentWidth: Int = 0
    private val bounds = StickyHeaderBounds()

    fun contains(y: Float): Boolean = bounds.contains(y)

    override fun onDrawOver(c: Canvas, parent: RecyclerView, state: RecyclerView.State) {
        bounds.clear()
        val topChild = parent.getChildAt(0) ?: return
        val topPosition = parent.getChildAdapterPosition(topChild)
        if (topPosition == RecyclerView.NO_POSITION) return

        val sections = adapter.getSectionPositions()
        val index = adapter.getCategoryIndexForPosition(topPosition)
        val headerPosition = sections.getOrNull(index) ?: return
        val headerView = getHeaderView(parent, headerPosition)
        val nextTop = sections.getOrNull(index + 1)?.let {
            parent.findViewHolderForAdapterPosition(it)?.itemView?.top
        }
        val offset = bounds.update(headerView.height, nextTop)

        c.save()
        c.translate(0f, offset.toFloat())
        headerView.draw(c)
        c.restore()
    }

    private fun getHeaderView(parent: RecyclerView, position: Int): View {
        if (position == cachedHeaderPosition && cachedHeaderView != null && cachedParentWidth == parent.width) {
            return cachedHeaderView!!
        }
        val holder = adapter.createViewHolder(parent, EmojiGridAdapter.VIEW_TYPE_HEADER)
        adapter.bindViewHolder(holder, position)
        val view = holder.itemView
        view.layoutDirection = parent.layoutDirection
        if (view is TextView) {
            view.textAlignment = View.TEXT_ALIGNMENT_VIEW_START
            view.textDirection = View.TEXT_DIRECTION_LOCALE
        }
        if (backgroundColor != 0) {
            view.setBackgroundColor(backgroundColor)
        }
        fixLayoutSize(parent, view)
        cachedHeaderPosition = position
        cachedHeaderView = view
        cachedParentWidth = parent.width
        return view
    }

    fun invalidateCache() {
        cachedHeaderPosition = RecyclerView.NO_POSITION
        cachedHeaderView = null
    }

    private fun fixLayoutSize(parent: ViewGroup, view: View) {
        val widthSpec = View.MeasureSpec.makeMeasureSpec(parent.width, View.MeasureSpec.EXACTLY)
        val heightSpec = View.MeasureSpec.makeMeasureSpec(parent.height, View.MeasureSpec.UNSPECIFIED)
        view.measure(widthSpec, heightSpec)
        view.layout(0, 0, view.measuredWidth, view.measuredHeight)
    }
}
