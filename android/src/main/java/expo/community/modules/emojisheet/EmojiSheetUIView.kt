package expo.community.modules.emojisheet

import android.content.Context
import android.content.res.Configuration
import android.graphics.drawable.GradientDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.ViewTreeObserver
import android.view.View
import android.view.ViewConfiguration
import android.view.VelocityTracker
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.PopupWindow
import android.widget.TextView
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.recyclerview.widget.GridLayoutManager
import androidx.recyclerview.widget.RecyclerView
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import java.util.Collections
import java.util.WeakHashMap
import kotlin.math.abs

class EmojiSheetUIView(context: Context) : LinearLayout(context) {

    companion object {
        private const val DEFAULT_NO_RESULTS_TEXT = "No emojis found"
        private val mountedPickers = Collections.newSetFromMap(WeakHashMap<EmojiSheetUIView, Boolean>())

        private val preferenceLoader = EmojiPreferenceLoader()

        private suspend fun ensurePreferencesLoaded(context: Context) {
            val appContext = context.applicationContext
            preferenceLoader.ensureLoaded {
                appContext.getSharedPreferences(EmojiRecents.PREFS, Context.MODE_PRIVATE).all
                EmojiSkinTonePicker.getPrefs(appContext).all
            }
        }

        suspend fun clearRecents(context: Context) {
            ensurePreferencesLoaded(context)
            context.getSharedPreferences(EmojiRecents.PREFS, Context.MODE_PRIVATE).edit().clear().apply()
            mountedPickers.toList().forEach { it.refreshRecents(emptyList()) }
        }

        suspend fun clearSkinTonePreferences(context: Context) {
            ensurePreferencesLoaded(context)
            EmojiSkinTonePicker.getPrefs(context).edit().clear().apply()
            mountedPickers.toList().forEach { it.refreshSkinTones(emptyMap<String, Int>()) }
        }

        private class Catalog(val categories: List<EmojiCategory>, val keywords: Map<String, List<String>>) {
            val itemsById = categories.asSequence().flatMap { it.data }.associateBy { it.id }
        }

        private val cacheScope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
        private val cacheMutex = Mutex()
        @Volatile
        private var cachedData: Catalog? = null

        fun warmCache(context: Context) {
            val appContext = context.applicationContext
            cacheScope.launch { ensurePreferencesLoaded(appContext) }
            if (cachedData != null) return
            cacheScope.launch {
                loadCachedData(appContext)
            }
        }

        private suspend fun loadCachedData(context: Context): Catalog {
            cachedData?.let { return it }

            return cacheMutex.withLock {
                cachedData?.let { return it }

                try {
                    val categories = EmojiData.loadCategories(context)
                    val keywords = loadAllKeywords(context)
                    Catalog(categories, keywords).also { cachedData = it }
                } catch (e: Exception) {
                    // Degrade to an empty data set instead of throwing an uncaught
                    // coroutine exception (which would crash the app). Not cached, so a
                    // later attempt can still succeed. Mirrors iOS, which returns [].
                    android.util.Log.e("EmojiSheet", "Failed to load emoji data", e)
                    Catalog(emptyList(), emptyMap())
                }
            }
        }

        private fun loadAllKeywords(context: Context): Map<String, List<String>> {
            val merged = mutableMapOf<String, MutableList<String>>()
            try {
                val translationFiles = context.assets.list("translations")?.filter { it.endsWith(".json") } ?: emptyList()
                for (file in translationFiles) {
                    val json = context.assets.open("translations/$file").bufferedReader().use { it.readText() }
                    val obj = org.json.JSONObject(json)
                    for (key in obj.keys()) {
                        val arr = obj.getJSONArray(key)
                        val keywords = merged.getOrPut(key) { mutableListOf() }
                        for (i in 0 until arr.length()) {
                            val normalizedKeyword = EmojiData.normalizeSearchText(arr.getString(i))
                            if (normalizedKeyword.isNotBlank()) {
                                keywords.add(normalizedKeyword)
                            }
                        }
                    }
                }
            } catch (e: Exception) {
                // Fallback or empty
            }
            return merged.mapValues { it.value.distinct() }
        }
    }

    var onEmojiSelected: ((Map<String, Any>) -> Unit)? = null
    var canSelectEmoji: (() -> Boolean)? = null
    var onSearchFocused: ((Boolean) -> Unit)? = null
    // Configurable properties
    var columns = PickerInputs.columns()
        set(value) { field = PickerInputs.columns(value) }
    var emojiSize = PickerInputs.emojiSize()
        set(value) { field = PickerInputs.emojiSize(value) }
    var showSearch: Boolean = true
        set(value) {
            if (field == value) return
            field = value
            if (!value) searchBar.reset()
        }
    var showRecents: Boolean = true
    private var tonePopup: PopupWindow? = null
    var enableSkinTones: Boolean = true
        set(value) {
            field = value
            if (!value) tonePopup?.dismiss()
        }
    var enableHaptics: Boolean = true
    var enableAnimations: Boolean = false
    var recentLimit = PickerInputs.recentLimit()
        set(value) { field = PickerInputs.recentLimit(value) }
    var categoryBarPosition: String = "top"
    var layoutDirectionProp: String = "auto"
        set(value) {
            field = value
            applyLayoutDirection()
        }
    var categoryNames: Map<String, String>? = null
    @Volatile
    var excludeEmojis: Set<String> = emptySet()
        set(value) {
            field = EmojiData.effectiveExclusions(value)
        }

    var onThemeChanged: ((EmojiSheetTheme) -> Unit)? = null
    private var followsSystemTheme = false
    private var currentTheme = EmojiSheetTheme.light
    private var allCategories: List<EmojiCategory> = emptyList()
    private var itemsById: Map<String, EmojiItem> = emptyMap()
    // Values are normalized once at load time so search scoring only compares strings.
    private var localizedKeywords: Map<String, List<String>> = emptyMap()

    private val searchBar: EmojiSearchBar
    private val categoryStrip: EmojiCategoryStrip
    private val recyclerView: RecyclerView
    private val gridAdapter: EmojiGridAdapter
    private val gridLayoutManager: GridLayoutManager
    private val stickyHeaderDecoration: StickyHeaderDecoration
    private val emptyStateLabel: TextView
    private val contentFrame: FrameLayout

    private var isSearchActive = false
    private var bottomPillContainer: View? = null
    private var bottomBarWrapper: FrameLayout? = null
    private val categorySync = GridCategorySync(::syncVisibleCategory)
    private var currentSearchQuery = ""
    private var isModal = false
    internal var sheetGestureState = SheetGestureState.COMPACT
        set(value) {
            if (value == field) return
            field = value
            if (value == SheetGestureState.MOVING) recyclerView.stopScroll()
            if (!value.acceptsInput) {
                cancelPendingInputEvents()
                importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            }
        }
    private var hasSearchFocus = false
    private var keyboardVisible = false
    private var embeddedImeBottom = 0
    private val gridLocation = IntArray(2)
    private val updateEmbeddedInsets = ViewTreeObserver.OnPreDrawListener {
        if (embeddedImeBottom > 0) updateKeyboardOverlap()
        true
    }
    private val keyboardResultBottomGapPx = (16f * context.resources.displayMetrics.density).toInt()
    private var baseRecyclerBottomPadding = 0
    private var keyboardRecyclerBottomPadding = 0
    private var viewScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var loadJob: Job? = null
    private var searchJob: Job? = null

    init {
        orientation = VERTICAL
        layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT)

        // Search bar
        searchBar = EmojiSearchBar(context, { query ->
            if (query != currentSearchQuery) onSearch(query)
        }, { hasFocus ->
            hasSearchFocus = hasFocus
            updateCategoryBarVisibility()
            onSearchFocused?.invoke(hasFocus)
        })
        addView(searchBar)

        categoryStrip = EmojiCategoryStrip(context) { index ->
            scrollToCategory(index)
        }
        addView(categoryStrip)

        // Grid
        gridAdapter = EmojiGridAdapter(
            theme = currentTheme,
            onEmojiClick = ::handleEmojiClick,
            onEmojiLongPress = ::showSkinTonePicker
        )

        gridLayoutManager = GridLayoutManager(context, columns)
        gridLayoutManager.spanSizeLookup = object : GridLayoutManager.SpanSizeLookup() {
            override fun getSpanSize(position: Int): Int {
                return if (gridAdapter.getItemViewType(position) == EmojiGridAdapter.VIEW_TYPE_HEADER) {
                    gridAdapter.spanCount
                } else {
                    1
                }
            }
        }

        stickyHeaderDecoration = StickyHeaderDecoration(gridAdapter, currentTheme.backgroundColor)
        recyclerView = object : RecyclerView(context) {
            override fun onInterceptTouchEvent(e: MotionEvent): Boolean {
                // Let RecyclerView track the gesture so header drags scroll normally. Keep
                // the DOWN off covered cells, including their delayed long-press callbacks.
                if (super.onInterceptTouchEvent(e)) return true
                return e.actionMasked == MotionEvent.ACTION_DOWN && stickyHeaderDecoration.contains(e.y)
            }
        }.apply {
            layoutManager = gridLayoutManager
            // Structural fades expose invisible click targets. Cell tap feedback is independent.
            itemAnimator = null
            adapter = gridAdapter
            addItemDecoration(stickyHeaderDecoration)
            setHasFixedSize(false)
            overScrollMode = View.OVER_SCROLL_NEVER
            isNestedScrollingEnabled = true
            val lp = LayoutParams(
                LayoutParams.MATCH_PARENT,
                0,
                1f
            )
            layoutParams = lp
        }

        recyclerView.addOnScrollListener(object : RecyclerView.OnScrollListener() {
            override fun onScrolled(rv: RecyclerView, dx: Int, dy: Int) {
                categorySync.onScrolled()
            }
        })
        recyclerView.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> categorySync.onLayout() }

        // Wrap grid + empty state in a FrameLayout so they share the same space
        val density = context.resources.displayMetrics.density
        emptyStateLabel = TextView(context).apply {
            text = DEFAULT_NO_RESULTS_TEXT
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            gravity = Gravity.CENTER_HORIZONTAL or Gravity.TOP
            visibility = View.GONE
            setPadding(0, (40 * density).toInt(), 0, 0)
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        }

        contentFrame = FrameLayout(context).apply {
            val lp = LayoutParams(LayoutParams.MATCH_PARENT, 0, 1f)
            layoutParams = lp
            addView(recyclerView.also {
                it.layoutParams = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT
                )
            })
            addView(emptyStateLabel)
        }
        addView(contentFrame)

        applyTheme(currentTheme)
        applyLayoutDirection()
    }

    fun configureForSheet(
        allowDismissGesture: Boolean,
        expand: () -> Unit,
        startPull: () -> Unit,
        drag: (Float) -> Unit,
        release: (Float, Float) -> Unit,
        cancel: () -> Unit
    ) {
        isModal = true
        // Material consumes nested scroll deltas even when dragging is disabled.
        // Leave embedded grids entirely to RecyclerView and their own ancestors.
        recyclerView.isNestedScrollingEnabled = allowDismissGesture
        recyclerView.addOnItemTouchListener(object : RecyclerView.SimpleOnItemTouchListener() {
            private val slop = ViewConfiguration.get(context).scaledTouchSlop
            private val activation = 24f * resources.displayMetrics.density
            private var downX = 0f
            private var downY = 0f
            private var tracking = false
            private var startedAtTop = false
            private var pulling = false
            private var velocity: VelocityTracker? = null

            override fun onInterceptTouchEvent(rv: RecyclerView, e: MotionEvent): Boolean {
                when (e.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        cancelPull()
                        tracking = true
                        startedAtTop = !rv.canScrollVertically(-1)
                        downX = e.rawX
                        downY = e.rawY
                        // Material can intercept the first MOVE before the grid
                        // can distinguish scrolling from a pull at the top.
                        if (sheetGestureState.protectsGridTouch(startedAtTop)) {
                            rv.parent?.requestDisallowInterceptTouchEvent(true)
                        }
                        if (sheetGestureState == SheetGestureState.MOVING) rv.stopScroll()
                    }
                    MotionEvent.ACTION_MOVE -> {
                        if (!tracking) return false
                        val dy = e.rawY - downY
                        if (abs(dy) <= slop || abs(dy) <= abs(e.rawX - downX)) return false
                        // A tap must still reach the cell while the sheet settles.
                        if (sheetGestureState == SheetGestureState.MOVING) return true
                        if (sheetGestureState == SheetGestureState.COMPACT && dy < 0f) {
                            expand()
                            return true
                        }
                        // A drag that began in the middle of the grid belongs
                        // to RecyclerView, even if it later reaches the first row.
                        tracking = false
                        if (allowDismissGesture && sheetGestureState == SheetGestureState.EXPANDED && dy > 0f &&
                            startedAtTop && !rv.canScrollVertically(-1)
                        ) {
                            velocity = VelocityTracker.obtain()
                            updatePull(e)
                            return true
                        }
                    }
                    else -> cancelPull()
                }
                return false
            }

            override fun onTouchEvent(rv: RecyclerView, e: MotionEvent) {
                val tracker = velocity ?: return
                when (e.actionMasked) {
                    MotionEvent.ACTION_MOVE -> updatePull(e)
                    MotionEvent.ACTION_UP -> {
                        val distance = recordMovement(e)
                        if (!pulling || distance == 0f) {
                            cancelPull()
                            return
                        }
                        tracker.computeCurrentVelocity(1000)
                        val speed = tracker.yVelocity
                        tracker.recycle()
                        velocity = null
                        pulling = false
                        release(distance, speed)
                    }
                    // Interruptions and pointer changes must never commit a pull.
                    else -> cancelPull()
                }
            }

            private fun updatePull(e: MotionEvent) {
                val distance = recordMovement(e)
                if (!pulling) {
                    if (distance == 0f) return
                    pulling = true
                    startPull()
                }
                drag(distance)
            }

            private fun recordMovement(e: MotionEvent): Float {
                // Translating the sheet changes local Y on the next event.
                val sample = MotionEvent.obtain(e)
                sample.setLocation(e.rawX, e.rawY)
                velocity?.addMovement(sample)
                sample.recycle()
                return (e.rawY - downY - activation).coerceAtLeast(0f)
            }

            private fun cancelPull() {
                tracking = false
                val tracker = velocity ?: return
                velocity = null
                tracker.recycle()
                if (pulling) {
                    pulling = false
                    cancel()
                }
            }
        })
    }

    // Block taps and long presses before the grid can perform feedback or save a selection.
    override fun dispatchTouchEvent(event: MotionEvent): Boolean =
        !sheetGestureState.acceptsInput || super.dispatchTouchEvent(event)

    override fun dispatchKeyEvent(event: KeyEvent): Boolean =
        !sheetGestureState.acceptsInput || super.dispatchKeyEvent(event)

    // The dialog owns its insets. An embedded grid can sit anywhere in the
    // window, including inside content already resized or scrolled above the IME.
    private fun updateKeyboardOverlap() {
        recyclerView.getLocationInWindow(gridLocation)
        val windowBottom = rootView.height
        val top = gridLocation[1]
        val bottom = minOf(top + recyclerView.height, windowBottom)
        val overlap = (bottom - maxOf(top, windowBottom - embeddedImeBottom)).coerceAtLeast(0)
        setKeyboardRecyclerBottomPadding(if (overlap > 0) overlap + keyboardResultBottomGapPx else 0)
    }

    fun setSheetBottomLift(lift: Int) {
        val translation = -lift.toFloat()
        val pill = bottomPillContainer ?: return
        if (pill.translationY != translation) pill.translationY = translation
    }

    fun setKeyboardDockedToSheet(visible: Boolean) {
        keyboardVisible = visible
        updateCategoryBarVisibility()
        setKeyboardRecyclerBottomPadding(if (visible) keyboardResultBottomGapPx else 0)
    }

    private fun updateCategoryBarVisibility() {
        categoryStrip.visibility = if (currentSearchQuery.isEmpty()) View.VISIBLE else View.GONE
        val pill = bottomPillContainer ?: return
        val showPill = currentSearchQuery.isEmpty() && !(hasSearchFocus && keyboardVisible)
        pill.visibility = if (showPill) View.VISIBLE else View.GONE
        updateRecyclerBottomPadding()
    }

    private fun setKeyboardRecyclerBottomPadding(bottomPadding: Int) {
        if (keyboardRecyclerBottomPadding == bottomPadding) return
        keyboardRecyclerBottomPadding = bottomPadding
        updateRecyclerBottomPadding()
    }

    /**
     * Call after setting configurable properties to apply grid + layout changes.
     * Safe to call repeatedly: grid settings are always refreshed, and the
     * category-bar hierarchy is only moved when the target position actually changes.
     */
    fun applyConfiguration() {
        if (gridLayoutManager.spanCount != columns) tonePopup?.dismiss()
        // Update grid adapter settings (idempotent — safe on every call)
        gridAdapter.spanCount = columns
        gridAdapter.configureCells(emojiSize, enableSkinTones, enableHaptics, enableAnimations)
        gridLayoutManager.spanCount = columns

        // Show/hide search
        searchBar.visibility = if (showSearch) View.VISIBLE else View.GONE

        applyCategoryBarPosition()
        updateCategoryBarVisibility()
    }

    private fun applyCategoryBarPosition() {
        if (categoryBarPosition == "bottom") {
            if (bottomBarWrapper != null) return // already wrapped; do not re-move the hierarchy
            moveCategoryBarToBottom()
        } else {
            if (bottomBarWrapper == null) {
                // Already in the default top layout.
                baseRecyclerBottomPadding = 0
                updateRecyclerBottomPadding()
                return
            }
            restoreCategoryBarToTop()
        }
    }

    private fun moveCategoryBarToBottom() {
        // Detach the strip and content frame from their current parents (whatever they are).
        (categoryStrip.parent as? android.view.ViewGroup)?.removeView(categoryStrip)
        (contentFrame.parent as? android.view.ViewGroup)?.removeView(contentFrame)

        val density = context.resources.displayMetrics.density
        val horizontalInset = (16 * density).toInt()
        val bottomInset = (8 * density).toInt()
        val stripHeight = (44 * density).toInt()
        val cornerRadius = 22 * density

        val wrapperFrame = FrameLayout(context).apply {
            layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, 0, 1f)
        }

        contentFrame.layoutParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.MATCH_PARENT
        )
        wrapperFrame.addView(contentFrame)

        // Floating pill container with rounded background
        val pillBackground = GradientDrawable().apply {
            setColor(currentTheme.categoryBarBackgroundColor)
            this.cornerRadius = cornerRadius
        }

        val pillContainer = FrameLayout(context).apply {
            background = pillBackground
            elevation = 8 * density
            clipToOutline = true
            outlineProvider = android.view.ViewOutlineProvider.BACKGROUND
        }

        categoryStrip.setBackgroundColor(android.graphics.Color.TRANSPARENT)
        categoryStrip.layoutParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            stripHeight
        )
        pillContainer.addView(categoryStrip)

        pillContainer.layoutParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            stripHeight
        ).apply {
            gravity = Gravity.BOTTOM
            setMargins(horizontalInset, 0, horizontalInset, bottomInset)
        }
        bottomPillContainer = pillContainer
        wrapperFrame.addView(pillContainer)

        // Bottom padding so grid content scrolls above the floating bar
        val totalBarSpace = stripHeight + bottomInset * 2
        baseRecyclerBottomPadding = totalBarSpace
        updateRecyclerBottomPadding()

        bottomBarWrapper = wrapperFrame
        addView(wrapperFrame)
    }

    private fun restoreCategoryBarToTop() {
        val wrapper = bottomBarWrapper ?: return
        // Detach views from the wrapper, then drop the wrapper itself.
        (categoryStrip.parent as? android.view.ViewGroup)?.removeView(categoryStrip)
        (contentFrame.parent as? android.view.ViewGroup)?.removeView(contentFrame)
        removeView(wrapper)
        bottomBarWrapper = null
        bottomPillContainer = null

        // Restore the default top order: searchBar, categoryStrip, contentFrame.
        categoryStrip.setBackgroundColor(android.graphics.Color.TRANSPARENT)
        categoryStrip.layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT)
        addView(categoryStrip, indexOfChild(searchBar) + 1)
        contentFrame.layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, 0, 1f)
        addView(contentFrame)

        categoryStrip.applyTheme(currentTheme)
        applyLayoutDirection()

        baseRecyclerBottomPadding = 0
        updateRecyclerBottomPadding()
    }

    private fun setGridItems(items: MutableList<EmojiGridAdapter.ListItem>, sectionPositions: List<Int>) {
        tonePopup?.dismiss()
        gridAdapter.setItems(items, sectionPositions)
        categorySync.onRebuild()
        stickyHeaderDecoration.invalidateCache()
        recyclerView.invalidateItemDecorations()
    }

    private fun updateRecyclerBottomPadding() {
        recyclerView.setPadding(
            recyclerView.paddingLeft,
            recyclerView.paddingTop,
            recyclerView.paddingRight,
            keyboardRecyclerBottomPadding +
                if (bottomPillContainer?.visibility == View.VISIBLE) baseRecyclerBottomPadding else 0
        )
        recyclerView.clipToPadding = false
    }

    var searchPlaceholder: String? = null
        set(value) {
            field = value
            searchBar.setHint(value)
        }
    var noResultsText: String? = null
        set(value) {
            field = value
            emptyStateLabel.text = value ?: DEFAULT_NO_RESULTS_TEXT
        }

    fun loadDataAsync() {
        loadJob?.cancel()
        val appContext = context.applicationContext
        loadJob = viewScope.launch {
            val data = cachedData ?: withContext(Dispatchers.Default) {
                loadCachedData(appContext)
            }
            ensurePreferencesLoaded(appContext)
            refreshSkinTones(EmojiSkinTonePicker.getPrefs(appContext).all)
            allCategories = data.categories
            localizedKeywords = data.keywords
            itemsById = data.itemsById
            val query = searchBar.query
            if (query.isEmpty() && !isSearchActive) buildAndSetItems() else onSearch(query)
        }
    }

    fun rebuildAfterPropChange() {
        if (allCategories.isEmpty()) return
        if (currentSearchQuery.isBlank()) buildAndSetItems() else onSearch(currentSearchQuery)
    }

    fun updateTheme(theme: String) {
        followsSystemTheme = theme == "system"
        applyTheme(EmojiSheetTheme.fromName(theme, resources.configuration.uiMode))
    }

    fun applyCustomTheme(theme: EmojiSheetTheme) {
        followsSystemTheme = false
        applyTheme(theme)
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        refreshSystemTheme(newConfig)
    }

    private fun refreshSystemTheme(configuration: Configuration) {
        if (!followsSystemTheme) return
        val theme = EmojiSheetTheme.fromName("system", configuration.uiMode)
        if (theme != currentTheme) applyTheme(theme)
    }

    private fun applyTheme(theme: EmojiSheetTheme) {
        // The adapter starts with the light palette, but modal chrome still needs its initial callback.
        if (theme != currentTheme) {
            tonePopup?.dismiss()
            currentTheme = theme
            gridAdapter.updateTheme(theme)
        }
        setBackgroundColor(theme.backgroundColor)
        searchBar.applyTheme(theme)
        categoryStrip.applyTheme(theme)
        (bottomPillContainer?.background as? GradientDrawable)?.setColor(theme.categoryBarBackgroundColor)
        recyclerView.setBackgroundColor(theme.backgroundColor)
        stickyHeaderDecoration.backgroundColor = theme.backgroundColor
        stickyHeaderDecoration.invalidateCache()
        emptyStateLabel.setTextColor(theme.textSecondaryColor)
        onThemeChanged?.invoke(theme)
    }

    private fun applyLayoutDirection() {
        val dir = when (layoutDirectionProp) {
            "rtl" -> View.LAYOUT_DIRECTION_RTL
            "ltr" -> View.LAYOUT_DIRECTION_LTR
            else -> View.LAYOUT_DIRECTION_LOCALE
        }

        layoutDirection = dir
        searchBar.layoutDirection = dir
        categoryStrip.applyLayoutDirection(dir)
        recyclerView.layoutDirection = dir
        contentFrame.layoutDirection = dir
        stickyHeaderDecoration.invalidateCache()
        recyclerView.invalidateItemDecorations()
        requestLayout()
    }

    private fun buildAndSetItems() {
        val items = mutableListOf<EmojiGridAdapter.ListItem>()
        val sectionPositions = mutableListOf<Int>()
        val headers = mutableListOf<EmojiGridAdapter.ListItem.Header>()

        fun addSection(key: String, entries: List<EmojiItem>) {
            if (entries.isEmpty()) return
            val header = EmojiGridAdapter.ListItem.Header(EmojiData.displayName(key, categoryNames), key)
            headers.add(header)
            sectionPositions.add(items.size)
            items.add(header)
            for (emoji in entries) {
                items.add(EmojiGridAdapter.ListItem.Emoji(emoji))
            }
        }

        if (canShowRecents) {
            addSection("frequently_used", recentItems(orderedRecentIds()))
        }
        for (cat in allCategories) {
            addSection(cat.title, cat.data.filter { it.id !in excludeEmojis })
        }

        categoryStrip.setCategories(headers)
        setGridItems(items, sectionPositions)
    }

    private fun scrollToCategory(index: Int) {
        val positions = gridAdapter.getSectionPositions()
        if (index in positions.indices) {
            categorySync.onTabScroll()
            gridLayoutManager.scrollToPositionWithOffset(positions[index], 0)
        }
    }

    private fun syncVisibleCategory() {
        if (isSearchActive) return
        val firstVisible = gridLayoutManager.findFirstVisibleItemPosition()
        if (firstVisible != RecyclerView.NO_POSITION) {
            categoryStrip.setSelectedCategory(gridAdapter.getCategoryIndexForPosition(firstVisible))
        }
    }

    // Search runs on a cancellable coroutine job. The generation counter remains
    // as a small secondary guard so stale results cannot apply after a newer query.
    private var searchGeneration = 0

    private fun onSearch(query: String) {
        val trimmedQuery = query.trim()
        currentSearchQuery = trimmedQuery
        updateCategoryBarVisibility()
        searchJob?.cancel()
        if (trimmedQuery.isEmpty()) {
            searchGeneration += 1
            isSearchActive = false
            emptyStateLabel.visibility = View.GONE
            recyclerView.visibility = View.VISIBLE
            buildAndSetItems()
            categoryStrip.setSelectedCategory(0)
            gridLayoutManager.scrollToPositionWithOffset(0, 0)
            return
        }

        isSearchActive = true
        emptyStateLabel.visibility = View.GONE
        recyclerView.visibility = View.VISIBLE
        setGridItems(mutableListOf(), emptyList())
        recyclerView.scrollToPosition(0)

        val generation = ++searchGeneration
        val categories = allCategories
        val keywords = localizedKeywords

        val exclude = excludeEmojis
        val header = EmojiGridAdapter.ListItem.Header(EmojiData.displayName("search_results", categoryNames), "search_results")
        searchJob = viewScope.launch {
            val results = withContext(Dispatchers.Default) {
                val normalizedQueryVariants = EmojiData.normalizedSearchVariants(trimmedQuery)
                val scored = mutableListOf<Pair<EmojiGridAdapter.ListItem.Emoji, Int>>()

                for (cat in categories) {
                    currentCoroutineContext().ensureActive()
                    for (emoji in cat.data) {
                        currentCoroutineContext().ensureActive()
                        if (emoji.id in exclude) continue
                        val score = relevanceScore(emoji, normalizedQueryVariants, keywords)
                        if (score > 0) {
                            scored.add(EmojiGridAdapter.ListItem.Emoji(emoji) to score)
                        }
                    }
                }

                scored.sortByDescending { it.second }
                val rows = ArrayList<EmojiGridAdapter.ListItem>(scored.size + 1)
                if (scored.isNotEmpty()) rows.add(header)
                scored.mapTo(rows) { it.first }
            }

            if (generation != searchGeneration) return@launch

            emptyStateLabel.visibility = if (results.isNotEmpty()) View.GONE else View.VISIBLE
            recyclerView.visibility = if (results.isNotEmpty()) View.VISIBLE else View.GONE
            setGridItems(results, if (results.isEmpty()) emptyList() else listOf(0))
            recyclerView.scrollToPosition(0)
        }
    }

    private fun handleEmojiClick(item: EmojiItem, displayEmoji: String) {
        selectEmoji(item, displayEmoji, toneChanged = false)
    }

    private fun selectEmoji(item: EmojiItem, displayEmoji: String, toneChanged: Boolean) {
        if (canSelectEmoji?.invoke() == false) return
        val prefs = context.getSharedPreferences(EmojiRecents.PREFS, Context.MODE_PRIVATE)
        val timeKey = EmojiRecents.timeKey(item.id)
        val now = System.currentTimeMillis()
        val history: MutableMap<String, Any?> = prefs.all.toMutableMap()
        history[timeKey] = now
        val keep = EmojiRecents.retainedCount((mountedPickers + this).map { it.recentLimit to it.excludeEmojis.size })
        val editor = prefs.edit().putLong(timeKey, now)
        EmojiRecents.keysToPrune(history, keep).forEach { editor.remove(it) }
        editor.apply()
        onEmojiSelected?.invoke(mapOf("emoji" to displayEmoji, "name" to item.name, "id" to item.id))
        val recentIds by lazy(LazyThreadSafetyMode.NONE) { orderedRecentIds() }
        val tones by lazy(LazyThreadSafetyMode.NONE) { EmojiSkinTonePicker.getPrefs(context).all }
        for (picker in mountedPickers.toList()) {
            if (picker === this && isModal) continue
            if (picker.canShowRecents) picker.refreshRecents(recentIds)
            if (toneChanged) picker.refreshSkinTones(tones)
        }
    }

    private fun showSkinTonePicker(anchorView: View, item: EmojiItem) {
        if (!enableSkinTones || !item.toneEnabled || item.id in excludeEmojis) return
        tonePopup?.dismiss()
        val picker = EmojiSkinTonePicker(context, currentTheme, enableHaptics) { selectedEmoji ->
            selectEmoji(item, selectedEmoji, toneChanged = true)
        }
        val popup = picker.show(anchorView, item) ?: return
        tonePopup = popup
        // The popup belongs to the window, so recycling its anchor won't close it automatically.
        val listener = object : View.OnAttachStateChangeListener {
            override fun onViewAttachedToWindow(view: View) = Unit
            override fun onViewDetachedFromWindow(view: View) = popup.dismiss()
        }
        anchorView.addOnAttachStateChangeListener(listener)
        popup.setOnDismissListener {
            anchorView.removeOnAttachStateChangeListener(listener)
            if (tonePopup === popup) tonePopup = null
        }
    }

    private val canShowRecents: Boolean
        get() = showRecents && !isSearchActive && allCategories.isNotEmpty()

    private fun orderedRecentIds(): List<String> {
        val history = context.getSharedPreferences(EmojiRecents.PREFS, Context.MODE_PRIVATE).all
        return EmojiRecents.orderedIds(history)
    }

    private fun recentItems(ids: List<String>): List<EmojiItem> =
        EmojiRecents.items(ids, itemsById, excludeEmojis, recentLimit)

    private fun refreshRecents(ids: List<String>) {
        if (!canShowRecents) return
        val key = "frequently_used"
        val header = EmojiGridAdapter.ListItem.Header(EmojiData.displayName(key, categoryNames), key)
        val atTop = !recyclerView.canScrollVertically(-1)
        if (!gridAdapter.updateRecents(header, recentItems(ids))) return
        tonePopup?.dismiss()
        categoryStrip.setCategories(gridAdapter.headers())
        stickyHeaderDecoration.invalidateCache()
        recyclerView.invalidateItemDecorations()
        if (atTop) {
            gridLayoutManager.scrollToPositionWithOffset(0, 0)
            categoryStrip.setSelectedCategory(0)
        }
    }

    private fun refreshSkinTones(snapshot: Map<String, *>) {
        tonePopup?.dismiss()
        gridAdapter.updateTones(snapshot)
    }

    private fun stripVariationSelectors(emoji: String): String {
        return emoji.filter { it.code != 0xFE0E && it.code != 0xFE0F }
    }

    // Relevance scoring for search results:
    // 100 = exact name match, 90 = name starts with, 80 = exact keyword,
    // 70 = keyword starts with, 50 = name contains, 30 = keyword contains,
    // 10 = localized keyword contains. Returns 0 for no match.
    private fun relevanceScore(
        emoji: EmojiItem,
        queryVariants: Set<String>,
        localizedKeywords: Map<String, List<String>>
    ): Int {
        // Check name
        for (variant in queryVariants) {
            if (emoji.normalizedName == variant) return 100
            if (emoji.normalizedName.startsWith(variant)) return 90
        }

        // Check built-in keywords
        var bestScore = 0
        for (kwNorm in emoji.normalizedKeywords) {
            for (variant in queryVariants) {
                if (kwNorm == variant) bestScore = maxOf(bestScore, 80)
                else if (kwNorm.startsWith(variant)) bestScore = maxOf(bestScore, 70)
                else if (kwNorm.contains(variant)) bestScore = maxOf(bestScore, 30)
            }
            if (bestScore >= 80) break
        }

        // Check name contains (lower priority than keyword exact/startsWith)
        if (bestScore < 50) {
            for (variant in queryVariants) {
                if (emoji.normalizedName.contains(variant)) bestScore = maxOf(bestScore, 50)
            }
        }

        if (bestScore > 0) return bestScore

        // Check localized keywords
        val localKw = localizedKeywords[emoji.emoji]
            ?: localizedKeywords[stripVariationSelectors(emoji.emoji)]
        if (localKw != null) {
            for (kw in localKw) {
                if (queryVariants.any { kw.contains(it) }) return 10
            }
        }

        return 0
    }

    override fun onDetachedFromWindow() {
        tonePopup?.dismiss()
        mountedPickers.remove(this)
        if (!isModal) {
            viewTreeObserver.removeOnPreDrawListener(updateEmbeddedInsets)
        }
        super.onDetachedFromWindow()
        loadJob?.cancel()
        searchJob?.cancel()
        viewScope.cancel()
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        refreshSystemTheme(resources.configuration)
        mountedPickers.add(this)
        // A first load publishes the catalog only after preferences are ready.
        if (allCategories.isNotEmpty()) {
            refreshSkinTones(EmojiSkinTonePicker.getPrefs(context).all)
            if (canShowRecents) refreshRecents(orderedRecentIds())
        }
        if (!viewScope.isActive) {
            viewScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
            // A detach cancels both the field debounce and any active search. Keep
            // completed results (and their scroll offset) when neither was pending.
            val query = searchBar.query
            if (allCategories.isEmpty()) {
                loadDataAsync()
            } else if (query != currentSearchQuery || (query.isNotEmpty() && searchJob?.isCancelled == true)) {
                onSearch(query)
            }
        }
        if (!isModal) {
            ViewCompat.setOnApplyWindowInsetsListener(this) { _, insets ->
                val ime = insets.getInsets(WindowInsetsCompat.Type.ime()).bottom
                keyboardVisible = ime > insets.getInsets(WindowInsetsCompat.Type.navigationBars()).bottom
                embeddedImeBottom = if (keyboardVisible) ime else 0
                updateCategoryBarVisibility()
                if (!keyboardVisible) setKeyboardRecyclerBottomPadding(0)
                insets
            }
            // Ancestor layout and scrolling can change overlap without new insets.
            viewTreeObserver.addOnPreDrawListener(updateEmbeddedInsets)
            ViewCompat.requestApplyInsets(this)
        }
    }
}
