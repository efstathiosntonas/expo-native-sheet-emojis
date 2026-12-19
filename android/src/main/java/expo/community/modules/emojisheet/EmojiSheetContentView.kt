package expo.community.modules.emojisheet

import android.annotation.SuppressLint
import android.content.Context
import android.os.Handler
import android.os.Looper
import expo.modules.kotlin.AppContext
import expo.modules.kotlin.viewevent.EventDispatcher
import expo.modules.kotlin.views.ExpoView
import java.util.UUID

@SuppressLint("ViewConstructor")
class EmojiSheetContentView(
    context: Context,
    appContext: AppContext
) : ExpoView(context, appContext) {

    // Let native child requests (async load, scrolling, search) relayout within Yoga's bounds.
    override val shouldUseAndroidLayout = true

    private val onEmojiSelected by EventDispatcher()
    private val onDismiss by EventDispatcher()
    private val onOpen by EventDispatcher()
    private val pickerView = EmojiSheetUIView(context)
    private var needsGridRebuild = false
    private var themeName = "light"
    private var customTheme: Map<String, Any>? = null

    init {
        pickerView.layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT)
        pickerView.onEmojiSelected = { data ->
            onEmojiSelected(data)
        }
        addView(pickerView)
        pickerView.loadDataAsync()
    }

    private var attachmentId: String? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    // A transient detach (layout reparenting, brief clipping) is followed by a
    // reattach on the same or next loop. Defer the dismiss one loop and skip it if
    // the view came back, so onDismiss fires only when the view stays detached.
    private val emitDismissIfStillDetached = Runnable {
        val id = attachmentId ?: return@Runnable
        if (isAttachedToWindow) return@Runnable
        attachmentId = null
        val event = mapOf("attachmentId" to id)
        // Fabric may already have removed the view's event target.
        appContext.registry.getModule("EmojiSheet")?.sendEvent("onEmojiSheetViewDismissed", event)
        onDismiss(event)
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        mainHandler.removeCallbacks(emitDismissIfStillDetached)
        if (attachmentId == null) {
            val id = UUID.randomUUID().toString()
            attachmentId = id
            onOpen(mapOf("attachmentId" to id))
        }
    }

    override fun onDetachedFromWindow() {
        super.onDetachedFromWindow()
        mainHandler.post(emitDismissIfStillDetached)
    }

    fun applyConfiguration() {
        pickerView.applyConfiguration()
        if (needsGridRebuild) {
            needsGridRebuild = false
            pickerView.rebuildAfterPropChange()
        }
    }

    fun updateTheme(theme: String) {
        themeName = theme
        applyTheme()
    }

    fun updateCustomTheme(values: Map<String, Any>?) {
        customTheme = values
        applyTheme()
    }

    private fun applyTheme() {
        if (themeName == "custom") {
            pickerView.applyCustomTheme(EmojiSheetTheme.custom(customTheme.orEmpty()))
        } else {
            pickerView.updateTheme(themeName)
        }
    }

    fun updateCategoryBarPosition(position: String) {
        pickerView.categoryBarPosition = position
    }

    fun updateLayoutDirection(direction: String) {
        pickerView.layoutDirectionProp = direction
    }

    fun updateColumns(columns: Int) {
        pickerView.columns = columns
    }

    fun updateEmojiSize(size: Float) {
        pickerView.emojiSize = size
    }

    fun updateRecentLimit(limit: Int) {
        val previous = pickerView.recentLimit
        pickerView.recentLimit = limit
        if (pickerView.recentLimit != previous) needsGridRebuild = true
    }

    fun updateShowSearch(show: Boolean) {
        pickerView.showSearch = show
    }

    fun updateShowRecents(show: Boolean) {
        if (pickerView.showRecents == show) return
        pickerView.showRecents = show
        needsGridRebuild = true
    }

    fun updateEnableSkinTones(enable: Boolean) {
        pickerView.enableSkinTones = enable
    }

    fun updateEnableHaptics(enable: Boolean) {
        pickerView.enableHaptics = enable
    }

    fun updateEnableAnimations(enable: Boolean) {
        pickerView.enableAnimations = enable
    }

    fun updateSearchPlaceholder(text: String?) {
        pickerView.searchPlaceholder = text
    }

    fun updateNoResultsText(text: String?) {
        pickerView.noResultsText = text
    }

    fun updateAccessibilityStrings(strings: Map<String, String>?) {
        pickerView.accessibilityStrings = strings
    }

    fun updateCategoryNames(names: Map<String, String>?) {
        if (pickerView.categoryNames == names) return
        pickerView.categoryNames = names
        needsGridRebuild = true
    }

    fun updateExcludeEmojis(ids: List<String>) {
        val previous = pickerView.excludeEmojis
        pickerView.excludeEmojis = ids.toSet()
        if (pickerView.excludeEmojis != previous) needsGridRebuild = true
    }
}
