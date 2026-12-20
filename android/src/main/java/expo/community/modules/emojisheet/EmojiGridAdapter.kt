package expo.community.modules.emojisheet

import android.graphics.Color
import android.graphics.Typeface
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import androidx.appcompat.widget.AppCompatTextView
import androidx.core.view.AccessibilityDelegateCompat
import androidx.core.view.ViewCompat
import androidx.core.view.accessibility.AccessibilityNodeInfoCompat
import androidx.recyclerview.widget.RecyclerView

class EmojiGridAdapter(
    private var theme: EmojiSheetTheme,
    private val onEmojiClick: (item: EmojiItem, displayEmoji: String) -> Unit,
    private val onEmojiLongPress: (view: View, item: EmojiItem) -> Unit
) : RecyclerView.Adapter<RecyclerView.ViewHolder>() {

    companion object {
        const val VIEW_TYPE_HEADER = 0
        const val VIEW_TYPE_EMOJI = 1
    }

    var spanCount: Int = PickerInputs.columns()
    private var emojiTextSize: Float = PickerInputs.emojiSize()
    private var enableSkinTones: Boolean = PickerInputs.enableSkinTones()
    private var enableHaptics: Boolean = PickerInputs.enableHaptics()
    private var enableAnimations: Boolean = PickerInputs.enableAnimations()

    fun configureCells(size: Float, skinTones: Boolean, haptics: Boolean, animations: Boolean) {
        // Tap animations read the flag at click time. The other options also affect bound views.
        enableAnimations = animations
        if (emojiTextSize == size && enableSkinTones == skinTones && enableHaptics == haptics) return
        emojiTextSize = size
        enableSkinTones = skinTones
        enableHaptics = haptics
        if (itemCount > 0) notifyItemRangeChanged(0, itemCount, Unit)
    }

    sealed class ListItem {
        data class Header(val title: String, val categoryKey: String) : ListItem()
        data class Emoji(val entry: EmojiItem) : ListItem()
    }

    private var items = mutableListOf<ListItem>()
    private var sectionPositions: List<Int> = emptyList()
    private var tones: Map<String, *> = emptyMap<String, Int>()
    private var accessibilityStrings: Map<String, *> = emptyMap<String, String>()

    fun updateAccessibilityStrings(strings: Map<String, *>) {
        if (accessibilityStrings == strings) return
        accessibilityStrings = strings
        if (itemCount > 0) notifyItemRangeChanged(0, itemCount, Unit)
    }

    private val skinToneHint = object : AccessibilityDelegateCompat() {
        override fun onInitializeAccessibilityNodeInfo(host: View, info: AccessibilityNodeInfoCompat) {
            super.onInitializeAccessibilityNodeInfo(host, info)
            info.hintText = EmojiLabels.accessibility("skinToneHint", accessibilityStrings)
        }
    }

    private fun emojiAt(holder: RecyclerView.ViewHolder): EmojiItem? {
        val position = holder.bindingAdapterPosition
        if (position == RecyclerView.NO_POSITION) return null
        return (items.getOrNull(position) as? ListItem.Emoji)?.entry
    }

    // The builder transfers ownership. Only this adapter may change the Recents prefix.
    fun setItems(newItems: MutableList<ListItem>, sections: List<Int>) {
        items = newItems
        sectionPositions = sections
        notifyDataSetChanged()
    }

    fun updateTones(snapshot: Map<String, *>) {
        val previous = tones
        if (previous == snapshot) return
        tones = snapshot
        items.forEachIndexed { index, row ->
            if (row is ListItem.Emoji && previous[row.entry.id] != snapshot[row.entry.id]) {
                notifyItemChanged(index, Unit)
            }
        }
    }

    private fun displayEmoji(item: EmojiItem): String {
        val tone = tones[item.id] as? Int ?: return item.emoji
        return item.applyingSkinTone(tone)
    }

    // Recents are always a prefix. Keep the remaining rows bound and shift only their header offsets.
    fun updateRecents(header: ListItem.Header, entries: List<EmojiItem>): Boolean {
        val oldSize = if ((items.firstOrNull() as? ListItem.Header)?.categoryKey == header.categoryKey) {
            sectionPositions.getOrNull(1) ?: items.size
        } else 0
        val rows = buildList<ListItem> {
            if (entries.isNotEmpty()) add(header)
            entries.forEach { add(ListItem.Emoji(it)) }
        }
        if (items.subList(0, oldSize) == rows) return false

        val delta = rows.size - oldSize
        sectionPositions = buildList {
            if (rows.isNotEmpty()) add(0)
            for (position in sectionPositions) {
                if (position >= oldSize) add(position + delta)
            }
        }
        val common = minOf(oldSize, rows.size)
        for (index in 0 until common) items[index] = rows[index]
        if (delta > 0) {
            items.addAll(common, rows.subList(common, rows.size))
            notifyItemRangeInserted(common, delta)
        } else if (delta < 0) {
            items.subList(common, oldSize).clear()
            notifyItemRangeRemoved(common, -delta)
        }
        if (common > 0) notifyItemRangeChanged(0, common, Unit)
        return true
    }

    fun headers() = sectionPositions.map { items[it] as ListItem.Header }

    fun getSectionPositions(): List<Int> = sectionPositions

    fun updateTheme(newTheme: EmojiSheetTheme) {
        theme = newTheme
        notifyDataSetChanged()
    }

    override fun getItemViewType(position: Int): Int = when (items[position]) {
        is ListItem.Header -> VIEW_TYPE_HEADER
        is ListItem.Emoji -> VIEW_TYPE_EMOJI
    }

    override fun getItemCount(): Int = items.size

    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): RecyclerView.ViewHolder {
        val density = parent.context.resources.displayMetrics.density
        return when (viewType) {
            VIEW_TYPE_HEADER -> {
                val tv = TextView(parent.context).apply {
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                    typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                    gravity = Gravity.START or Gravity.CENTER_VERTICAL
                    textAlignment = View.TEXT_ALIGNMENT_VIEW_START
                    textDirection = View.TEXT_DIRECTION_LOCALE
                    val pad = (16 * density).toInt()
                    setPadding(pad, pad, pad, (8 * density).toInt())
                    layoutParams = RecyclerView.LayoutParams(
                        RecyclerView.LayoutParams.MATCH_PARENT,
                        RecyclerView.LayoutParams.WRAP_CONTENT
                    )
                }
                ViewCompat.setAccessibilityHeading(tv, true)
                HeaderVH(tv)
            }
            else -> {
                val container = FrameLayout(parent.context).apply {
                    layoutParams = RecyclerView.LayoutParams(
                        RecyclerView.LayoutParams.MATCH_PARENT,
                        EmojiGridMetrics.emojiCellPx(emojiTextSize, parent.context.resources.displayMetrics)
                    )
                }
                val tv = AppCompatTextView(parent.context).apply {
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, emojiTextSize)
                    gravity = Gravity.CENTER
                    layoutParams = FrameLayout.LayoutParams(
                        FrameLayout.LayoutParams.MATCH_PARENT,
                        FrameLayout.LayoutParams.MATCH_PARENT
                    )
                }
                container.addView(tv)
                val holder = EmojiVH(container, tv)
                container.setOnClickListener { view ->
                    val entry = emojiAt(holder) ?: return@setOnClickListener
                    if (enableHaptics) {
                        view.performHapticFeedback(android.view.HapticFeedbackConstants.KEYBOARD_TAP)
                    }
                    if (enableAnimations) {
                        view.animate().cancel()
                        view.animate().scaleX(0.85f).scaleY(0.85f).setDuration(80).withEndAction {
                            view.animate().scaleX(1f).scaleY(1f).setDuration(80).start()
                        }.start()
                    }
                    onEmojiClick(entry, displayEmoji(entry))
                }
                container.setOnLongClickListener { view ->
                    val entry = emojiAt(holder)
                    if (entry == null || !entry.toneEnabled || !enableSkinTones) return@setOnLongClickListener false
                    onEmojiLongPress(view, entry)
                    true
                }
                holder
            }
        }
    }

    override fun onBindViewHolder(holder: RecyclerView.ViewHolder, position: Int) {
        when (val item = items[position]) {
            is ListItem.Header -> {
                val h = holder as HeaderVH
                h.textView.text = item.title
                h.textView.setTextColor(theme.textSecondaryColor)
                h.textView.contentDescription = EmojiLabels.category(item.categoryKey, item.title)
            }
            is ListItem.Emoji -> {
                val h = holder as EmojiVH
                // Cancel any in-flight animation from a previous binding to prevent stale end-actions on recycled views
                h.container.animate().cancel()
                h.container.scaleX = 1f
                h.container.scaleY = 1f
                val emoji = displayEmoji(item.entry)
                h.textView.text = emoji
                h.container.contentDescription = emoji
                h.container.isHapticFeedbackEnabled = enableHaptics
                h.textView.setTextSize(TypedValue.COMPLEX_UNIT_SP, emojiTextSize)
                val cellHeight = EmojiGridMetrics.emojiCellPx(emojiTextSize, h.container.resources.displayMetrics)
                h.container.layoutParams.let { params ->
                    if (params.height != cellHeight) {
                        params.height = cellHeight
                        h.container.layoutParams = params
                    }
                }
                // Prevent theme text color from washing out color emojis
                h.textView.setTextColor(Color.BLACK)
                h.textView.alpha = 1.0f
                val toneEnabled = item.entry.toneEnabled && enableSkinTones
                h.container.isLongClickable = toneEnabled
                ViewCompat.setAccessibilityDelegate(h.container, if (toneEnabled) skinToneHint else null)
            }
        }
    }

    fun getCategoryIndexForPosition(position: Int): Int = sectionPositions.categoryIndexAt(position)

    class HeaderVH(val textView: TextView) : RecyclerView.ViewHolder(textView)
    class EmojiVH(val container: FrameLayout, val textView: AppCompatTextView) :
        RecyclerView.ViewHolder(container)
}
