package expo.community.modules.emojisheet

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.animation.AccelerateDecelerateInterpolator
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import androidx.core.graphics.Insets
import androidx.core.view.AccessibilityDelegateCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.accessibility.AccessibilityNodeInfoCompat
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import expo.modules.kotlin.Promise
import expo.modules.kotlin.functions.Coroutine
import expo.modules.kotlin.functions.Queues
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition

class EmojiSheetModule : Module() {
    private inner class Presentation(
        val dialog: BottomSheetDialog,
        val lifecycle: Lifecycle,
        val promise: Promise
    ) : DefaultLifecycleObserver {
        val dismissPromises = mutableListOf<Promise>()
        var result: Bundle? = null
        var opened = false

        override fun onDestroy(owner: LifecycleOwner) {
            dismissSheet(dialog)
            finishDismissal(this)
        }
    }

    private var currentPresentation: Presentation? = null
    private var bottomSheetContentView: View? = null
    private var isAnimatingClose = false

    override fun definition() =
        ModuleDefinition {
            Name("EmojiSheet")

            Events("onSheetOpened", "onEmojiSheetViewDismissed")

            OnCreate {
                val ctx = appContext.reactContext ?: return@OnCreate
                EmojiSheetUIView.warmCache(ctx)
            }

            OnDestroy {
                if (Looper.myLooper() == Looper.getMainLooper()) {
                    tearDownPresentation()
                } else {
                    Handler(Looper.getMainLooper()).post { tearDownPresentation() }
                }
            }

            AsyncFunction("present") { options: Map<String, Any>, promise: Promise ->
                presentSheet(options, promise)
            }.runOnQueue(Queues.MAIN)

            AsyncFunction("dismiss") { promise: Promise ->
                val presentation = currentPresentation
                if (presentation == null) {
                    promise.resolve()
                } else {
                    presentation.dismissPromises.add(promise)
                    dismissSheet(presentation.dialog)
                }
            }.runOnQueue(Queues.MAIN)

            AsyncFunction("clearRecents").Coroutine { ->
                appContext.reactContext?.let { EmojiSheetUIView.clearRecents(it) }
            }.runOnQueue(Queues.MAIN)

            AsyncFunction("clearSkinTonePreferences").Coroutine { ->
                appContext.reactContext?.let { EmojiSheetUIView.clearSkinTonePreferences(it) }
            }.runOnQueue(Queues.MAIN)

            View(EmojiSheetContentView::class) {
                Prop("theme") { view: EmojiSheetContentView, theme: String? ->
                    view.updateTheme(theme ?: "light")
                }
                Prop("categoryBarPosition") { view: EmojiSheetContentView, position: String? ->
                    view.updateCategoryBarPosition(position ?: "top")
                }
                Prop("layoutDirection") { view: EmojiSheetContentView, direction: String? ->
                    view.updateLayoutDirection(direction ?: "auto")
                }
                Prop("columns") { view: EmojiSheetContentView, columns: Int? ->
                    view.updateColumns(columns ?: PickerInputs.columns())
                }
                Prop("emojiSize") { view: EmojiSheetContentView, size: Double? ->
                    view.updateEmojiSize(size?.toFloat() ?: PickerInputs.emojiSize())
                }
                Prop("recentLimit") { view: EmojiSheetContentView, limit: Int? ->
                    view.updateRecentLimit(limit ?: PickerInputs.recentLimit())
                }
                Prop("showSearch") { view: EmojiSheetContentView, show: Boolean? ->
                    view.updateShowSearch(show ?: true)
                }
                Prop("showRecents") { view: EmojiSheetContentView, show: Boolean? ->
                    view.updateShowRecents(show ?: true)
                }
                Prop("enableSkinTones") { view: EmojiSheetContentView, enable: Boolean? ->
                    view.updateEnableSkinTones(enable ?: true)
                }
                Prop("enableHaptics") { view: EmojiSheetContentView, enable: Boolean? ->
                    view.updateEnableHaptics(enable ?: true)
                }
                Prop("enableAnimations") { view: EmojiSheetContentView, enable: Boolean? ->
                    view.updateEnableAnimations(enable ?: false)
                }
                Prop("searchPlaceholder") { view: EmojiSheetContentView, text: String? ->
                    view.updateSearchPlaceholder(text)
                }
                Prop("noResultsText") { view: EmojiSheetContentView, text: String? ->
                    view.updateNoResultsText(text)
                }
                Prop("categoryNames") { view: EmojiSheetContentView, names: Map<String, String>? ->
                    view.updateCategoryNames(names)
                }
                Prop("excludeEmojis") { view: EmojiSheetContentView, ids: List<String>? ->
                    view.updateExcludeEmojis(ids ?: emptyList())
                }
                OnViewDidUpdateProps { view: EmojiSheetContentView ->
                    view.applyConfiguration()
                }
                Events("onEmojiSelected", "onDismiss", "onOpen")
            }
        }

    private fun presentSheet(options: Map<String, Any>, promise: Promise) {
        val previous = currentPresentation
        when (EmojiSheetPresentationGate.decide(
            hasCurrent = previous != null,
            isClosing = previous != null &&
                (previous.result != null || isAnimatingClose || !previous.dialog.isShowing),
            isAttached = previous != null && previous.lifecycle.currentState != Lifecycle.State.DESTROYED
        )) {
            EmojiSheetPresentationGate.Decision.REJECT -> {
                promise.resolve(cancelledResult())
                return
            }
            EmojiSheetPresentationGate.Decision.REPLACE -> previous?.let {
                dismissSheet(it.dialog)
                finishDismissal(it)
            }
            EmojiSheetPresentationGate.Decision.PRESENT -> Unit
        }
        val activity = appContext.currentActivity
        val lifecycle = (activity as? LifecycleOwner)?.lifecycle
        if (activity == null || activity.isFinishing || activity.isDestroyed ||
            lifecycle == null || lifecycle.currentState == Lifecycle.State.DESTROYED
        ) {
            promise.resolve(cancelledResult())
            return
        }
        val themeString = options["theme"] as? String ?: "light"
        val density = activity.resources.displayMetrics.density

        // Parse new options
        @Suppress("UNCHECKED_CAST")
        val snapPoints = (options["snapPoints"] as? List<*>)?.mapNotNull { (it as? Number)?.toDouble() } ?: listOf(0.5, 1.0)
        val columns = (options["columns"] as? Number)?.toInt() ?: PickerInputs.columns()
        val emojiSize = (options["emojiSize"] as? Number)?.toFloat() ?: PickerInputs.emojiSize()
        val showSearch = options["showSearch"] as? Boolean ?: true
        val showRecents = options["showRecents"] as? Boolean ?: true
        val enableSkinTones = options["enableSkinTones"] as? Boolean ?: true
        val enableHaptics = options["enableHaptics"] as? Boolean ?: true
        val enableAnimations = options["enableAnimations"] as? Boolean ?: false
        val recentLimit = (options["recentLimit"] as? Number)?.toInt() ?: PickerInputs.recentLimit()
        val gestureEnabled = options["gestureEnabled"] as? Boolean ?: true
        val backdropOpacity = (options["backdropOpacity"] as? Number)?.toFloat()
        val categoryBarPosition = options["categoryBarPosition"] as? String ?: "top"
        val layoutDirection = options["layoutDirection"] as? String ?: "auto"
        val categoryNames = PickerInputs.categoryNames(options["categoryNames"])
        @Suppress("UNCHECKED_CAST")
        val excludeEmojis = ((options["excludeEmojis"] as? List<*>)?.filterIsInstance<String>() ?: emptyList()).toSet()

        val bottomSheet = BottomSheetDialog(activity).apply {
            setCancelable(true)
            setCanceledOnTouchOutside(gestureEnabled)
        }

        val presentation = Presentation(bottomSheet, lifecycle, promise)
        val presentationId = options["presentationId"] as? String
        fun isCurrent() = currentPresentation === presentation && presentation.result == null

        val pickerView = EmojiSheetUIView(activity)
        // Apply configurable properties
        pickerView.columns = columns
        pickerView.emojiSize = emojiSize
        pickerView.showSearch = showSearch
        pickerView.showRecents = showRecents
        pickerView.enableSkinTones = enableSkinTones
        pickerView.enableHaptics = enableHaptics
        pickerView.enableAnimations = enableAnimations
        pickerView.recentLimit = recentLimit
        pickerView.categoryBarPosition = categoryBarPosition
        pickerView.layoutDirectionProp = layoutDirection
        pickerView.categoryNames = categoryNames
        pickerView.excludeEmojis = excludeEmojis
        (options["searchPlaceholder"] as? String)?.let { pickerView.searchPlaceholder = it }
        (options["noResultsText"] as? String)?.let { pickerView.noResultsText = it }

        pickerView.canSelectEmoji = { isCurrent() && !isAnimatingClose }
        pickerView.onEmojiSelected = selection@{ data ->
            if (!isCurrent() || isAnimatingClose) return@selection
            dismissSheet(bottomSheet, Bundle().apply {
                putString("emoji", data["emoji"] as? String ?: "")
                putString("name", data["name"] as? String ?: "")
                putString("id", data["id"] as? String ?: "")
            })
        }

        // Drag handle
        val handleTargetHeight = (24 * density).toInt()
        val handleBar = View(activity).apply {
            val width = (40 * density).toInt()
            val height = (4 * density).toInt()
            layoutParams = FrameLayout.LayoutParams(width, height, Gravity.TOP or Gravity.CENTER_HORIZONTAL).apply {
                topMargin = (8 * density).toInt()
            }
            background = GradientDrawable().apply {
                cornerRadius = height / 2f
            }
        }
        val handleTouchTarget = FrameLayout(activity).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                handleTargetHeight
            )
            contentDescription = "Dismiss emoji sheet"
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
            isClickable = true
            isFocusable = true
            setOnClickListener { dismissSheet(bottomSheet) }
            ViewCompat.setAccessibilityDelegate(this, object : AccessibilityDelegateCompat() {
                override fun onInitializeAccessibilityNodeInfo(host: View, info: AccessibilityNodeInfoCompat) {
                    super.onInitializeAccessibilityNodeInfo(host, info)
                    info.className = Button::class.java.name
                    info.hintText = "Double tap to dismiss."
                }
            })
            addView(handleBar)
        }

        // Container
        val halfExpandedRatio = (snapPoints.firstOrNull()?.toFloat() ?: 0.5f).coerceIn(0.05f, 1f)
        val expandedRatio = maxOf(
            halfExpandedRatio,
            (snapPoints.getOrNull(1)?.toFloat() ?: 1f).coerceIn(0.05f, 1f)
        )
        val fullHeightOnly = halfExpandedRatio >= 1f
        val initialState = if (fullHeightOnly) {
            BottomSheetBehavior.STATE_EXPANDED
        } else {
            BottomSheetBehavior.STATE_HALF_EXPANDED
        }
        val minSheetHeight = (activity.resources.displayMetrics.heightPixels * halfExpandedRatio).toInt()
        val cornerRadius = 16 * density
        val container = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            minimumHeight = minSheetHeight
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            background = GradientDrawable().apply {
                cornerRadii = floatArrayOf(cornerRadius, cornerRadius, cornerRadius, cornerRadius, 0f, 0f, 0f, 0f)
            }
            clipToOutline = true
            outlineProvider = android.view.ViewOutlineProvider.BACKGROUND
            addView(handleTouchTarget)
            val pickerLp = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f
            )
            addView(pickerView, pickerLp)
        }

        pickerView.onThemeChanged = { theme ->
            (handleBar.background as GradientDrawable).setColor(theme.handleColor)
            (container.background as GradientDrawable).setColor(theme.backgroundColor)
            bottomSheet.window?.setDimAmount(backdropOpacity ?: theme.defaultBackdropOpacity)
        }
        if (themeString == "custom") {
            pickerView.applyCustomTheme(customTheme(options))
        } else {
            pickerView.updateTheme(themeString)
        }
        pickerView.applyConfiguration()
        bottomSheet.setContentView(container)

        var bars = Insets.NONE
        var expandedTop = (activity.resources.displayMetrics.heightPixels * (1f - expandedRatio)).toInt()
        var keyboardHeight = 0
        var hidingKeyboardForDrag = false

        fun updateGestureState(state: Int) {
            // Docking the keyboard can move just the expanded stop.
            val equalStops = fullHeightOnly || (halfExpandedRatio == expandedRatio && keyboardHeight == 0)
            pickerView.sheetGestureState = pickerView.sheetGestureState.onMaterialState(state, equalStops)
        }

        fun settleAt(state: Int) {
            val behavior = bottomSheet.behavior
            if (currentPresentation?.dialog !== bottomSheet || isAnimatingClose ||
                behavior.state == state || behavior.state == BottomSheetBehavior.STATE_HIDDEN ||
                behavior.state == BottomSheetBehavior.STATE_DRAGGING
            ) return
            behavior.state = state
        }

        fun dismissKeyboardForDrag() {
            if (currentPresentation?.dialog !== bottomSheet || isAnimatingClose || hidingKeyboardForDrag) return
            val editor = bottomSheet.currentFocus?.takeIf { it.onCheckIsTextEditor() } ?: return
            val token = editor.windowToken ?: bottomSheet.window?.decorView?.windowToken ?: return
            hidingKeyboardForDrag = true
            editor.context.getSystemService(InputMethodManager::class.java)?.hideSoftInputFromWindow(token, 0)
            editor.clearFocus()
            if (keyboardHeight == 0) hidingKeyboardForDrag = false
        }

        pickerView.onSearchFocused = { focused ->
            if (focused) {
                hidingKeyboardForDrag = false
                settleAt(BottomSheetBehavior.STATE_EXPANDED)
            } else if (!hidingKeyboardForDrag) {
                settleAt(initialState)
            }
        }
        pickerView.configureForSheet(
            allowDismissGesture = gestureEnabled,
            expand = { settleAt(BottomSheetBehavior.STATE_EXPANDED) },
            startPull = {
                if (currentPresentation?.dialog === bottomSheet && !isAnimatingClose) {
                    bottomSheetContentView?.animate()?.cancel()
                    dismissKeyboardForDrag()
                }
            },
            drag = { distance ->
                if (isCurrent() && pickerView.sheetGestureState == SheetGestureState.EXPANDED) {
                    bottomSheetContentView?.translationY = distance
                }
            },
            release = { distance, velocity -> finishSheetDrag(bottomSheet, pickerView, distance, velocity) },
            cancel = { resetSheetDrag(bottomSheet) }
        )

        fun updateSheetBounds() {
            if (currentPresentation?.dialog !== bottomSheet || isAnimatingClose) return
            val sheet = container.parent as? View ?: return
            val parentHeight = (sheet.parent as? View)?.height ?: return
            if (parentHeight == 0) return
            val behavior = bottomSheet.behavior
            val offset = ((parentHeight * (1f - expandedRatio)).toInt() - keyboardHeight).coerceAtLeast(0)
            if (expandedTop != offset) {
                expandedTop = offset
                behavior.expandedOffset = offset
                sheet.requestLayout()
            }
            val peek = (parentHeight * halfExpandedRatio).toInt()
            if (behavior.peekHeight != peek) behavior.peekHeight = peek

            val visibleBottom = parentHeight - maxOf(keyboardHeight, bars.bottom)
            val moving = behavior.state == BottomSheetBehavior.STATE_DRAGGING ||
                behavior.state == BottomSheetBehavior.STATE_SETTLING
            val inset = SheetBottomInset.resolve(
                sheetTop = sheet.top,
                expandedTop = offset,
                contentBottom = container.bottom,
                visibleBottom = visibleBottom,
                contentHeight = container.height,
                moving = moving
            )
            container.setPadding(
                (bars.left - sheet.paddingLeft).coerceAtLeast(0),
                (bars.top - sheet.top - container.top).coerceAtLeast(0),
                (bars.right - sheet.paddingRight).coerceAtLeast(0),
                inset.padding
            )
            pickerView.setSheetBottomLift(inset.lift)
        }

        // Material applies its position after laying out the child. Also update
        // after size changes that keep the same state (rotation, split screen).
        container.viewTreeObserver.addOnGlobalLayoutListener { updateSheetBounds() }
        ViewCompat.setOnApplyWindowInsetsListener(container) { _, insets ->
            bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            val ime = insets.getInsets(WindowInsetsCompat.Type.ime()).bottom
            val wasVisible = keyboardHeight > 0
            val visible = ime > insets.getInsets(WindowInsetsCompat.Type.navigationBars()).bottom
            keyboardHeight = if (visible) ime else 0
            updateSheetBounds()
            if (visible != wasVisible) {
                updateGestureState(bottomSheet.behavior.state)
                pickerView.setKeyboardDockedToSheet(visible)
                if (!hidingKeyboardForDrag) {
                    settleAt(if (visible) BottomSheetBehavior.STATE_EXPANDED else initialState)
                }
                if (!visible) hidingKeyboardForDrag = false
            }
            insets
        }

        // Strip ALL backgrounds from BottomSheet internals
        bottomSheet.setOnShowListener { dlg ->
            if (!isCurrent() || presentation.opened || !bottomSheet.isShowing) return@setOnShowListener
            if (activity.isFinishing || activity.isDestroyed || activity !== appContext.currentActivity) {
                dismissSheet(bottomSheet)
                return@setOnShowListener
            }
            presentation.opened = true
            val d = dlg as BottomSheetDialog
            val bottomSheetInternal = d.findViewById<View>(com.google.android.material.R.id.design_bottom_sheet)
            bottomSheetContentView = bottomSheetInternal
            d.findViewById<View>(com.google.android.material.R.id.container)?.fitsSystemWindows = false
            d.findViewById<View>(com.google.android.material.R.id.coordinator)?.fitsSystemWindows = false
            bottomSheetInternal?.apply {
                fitsSystemWindows = false
                setBackgroundColor(Color.TRANSPARENT)
                (parent as? View)?.setBackgroundColor(Color.TRANSPARENT)
                layoutParams = layoutParams.apply { height = ViewGroup.LayoutParams.MATCH_PARENT }
            }
            bottomSheet.window?.let { window ->
                WindowCompat.setDecorFitsSystemWindows(window, false)
                window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_NOTHING)
            }
            ViewCompat.requestApplyInsets(container)
            sendEvent("onSheetOpened", Bundle().apply {
                if (presentationId != null) putString("presentationId", presentationId)
            })
        }

        bottomSheet.window?.let { window ->
            WindowCompat.setDecorFitsSystemWindows(window, false)
            window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_NOTHING)
        }

        updateGestureState(initialState)
        bottomSheet.behavior.apply {
            isFitToContents = fullHeightOnly
            if (!fullHeightOnly) this.halfExpandedRatio = halfExpandedRatio
            state = initialState
            expandedOffset = expandedTop
            peekHeight = minSheetHeight
            isHideable = true
            skipCollapsed = false
            isDraggable = gestureEnabled
            addBottomSheetCallback(object : BottomSheetBehavior.BottomSheetCallback() {
                override fun onStateChanged(bottomSheet: View, newState: Int) {
                    if (!isCurrent()) return
                    if (newState == BottomSheetBehavior.STATE_DRAGGING) {
                        dismissKeyboardForDrag()
                    }
                    updateSheetBounds()
                    updateGestureState(newState)
                }

                override fun onSlide(bottomSheet: View, slideOffset: Float) = updateSheetBounds()
            })
        }

        bottomSheet.setOnDismissListener { finishDismissal(presentation) }
        currentPresentation = presentation
        pickerView.loadDataAsync()
        try {
            bottomSheet.show()
        } catch (error: RuntimeException) {
            currentPresentation = null
            if (error !is WindowManager.BadTokenException && error !is WindowManager.InvalidDisplayException) {
                throw error
            }
            promise.resolve(cancelledResult())
            return
        }
        lifecycle.addObserver(presentation)
    }

    private fun cancelledResult() = Bundle().apply { putBoolean("cancelled", true) }

    private fun tearDownPresentation() {
        val presentation = currentPresentation ?: return
        currentPresentation = null
        bottomSheetContentView = null
        isAnimatingClose = false
        presentation.lifecycle.removeObserver(presentation)
        if (presentation.dialog.isShowing) presentation.dialog.dismiss()
    }

    private fun dismissSheet(dialog: BottomSheetDialog, result: Bundle = cancelledResult()) {
        val presentation = currentPresentation ?: return
        if (presentation.dialog !== dialog || presentation.result != null || !dialog.isShowing) return
        presentation.result = result
        dialog.dismiss()
    }

    private fun finishDismissal(presentation: Presentation) {
        if (currentPresentation !== presentation) return
        currentPresentation = null
        presentation.lifecycle.removeObserver(presentation)
        bottomSheetContentView = null
        isAnimatingClose = false
        presentation.promise.resolve(presentation.result ?: cancelledResult())
        presentation.dismissPromises.forEach { it.resolve() }
    }

    private fun resetSheetDrag(bottomSheet: BottomSheetDialog) {
        if (currentPresentation?.dialog !== bottomSheet || isAnimatingClose) return
        val sheetView = bottomSheetContentView ?: return
        sheetView.animate()
            .translationY(0f)
            .setDuration(180)
            .setInterpolator(AccelerateDecelerateInterpolator())
            .start()
    }

    private fun finishSheetDrag(
        bottomSheet: BottomSheetDialog,
        pickerView: EmojiSheetUIView,
        distance: Float,
        velocityY: Float
    ) {
        if (currentPresentation?.dialog !== bottomSheet || isAnimatingClose) return
        val sheetView = bottomSheetContentView ?: return
        if (pickerView.sheetGestureState != SheetGestureState.EXPANDED ||
            !GridPullRelease.dismisses(distance, velocityY, sheetView.height.toFloat(), sheetView.resources.displayMetrics.density)
        ) {
            resetSheetDrag(bottomSheet)
            return
        }

        isAnimatingClose = true
        pickerView.sheetGestureState = SheetGestureState.CLOSING
        bottomSheet.behavior.isDraggable = false
        sheetView.animate().cancel()
        sheetView.animate()
            .translationY(sheetView.height.toFloat())
            .setDuration(220)
            .setInterpolator(AccelerateDecelerateInterpolator())
            // Animator listeners receive onAnimationEnd even on cancellation.
            // A withEndAction callback would be discarded, leaving the guard set.
            .setListener(object : AnimatorListenerAdapter() {
                override fun onAnimationEnd(animation: Animator) {
                    sheetView.animate().setListener(null)
                    if (currentPresentation?.dialog !== bottomSheet) return
                    isAnimatingClose = false
                    dismissSheet(bottomSheet)
                }
            })
            .start()
    }

    private fun customTheme(options: Map<String, Any>): EmojiSheetTheme {
        fun color(key: String) = parseColor(options[key] as? String)

        val defaults = EmojiSheetTheme.light
        val background = color("backgroundColor") ?: defaults.backgroundColor
        val secondary = color("textSecondaryColor") ?: defaults.textSecondaryColor
        val accent = color("accentColor") ?: defaults.accentColor
        val divider = color("dividerColor") ?: defaults.dividerColor
        return defaults.copy(
            backgroundColor = background,
            searchBarBackgroundColor = color("searchBarBackgroundColor") ?: defaults.searchBarBackgroundColor,
            textColor = color("textColor") ?: defaults.textColor,
            textSecondaryColor = secondary,
            dividerColor = divider,
            accentColor = accent,
            categoryIconColor = color("categoryIconColor") ?: secondary,
            categoryActiveIconColor = color("categoryActiveIconColor") ?: accent,
            categoryActiveBackgroundColor = color("categoryActiveBackgroundColor") ?: divider,
            handleColor = color("handleColor") ?: defaults.handleColor,
            categoryBarBackgroundColor = color("categoryBarBackgroundColor") ?: background,
            searchTextColor = color("searchTextColor"),
            placeholderTextColor = color("placeholderTextColor"),
            selectionColor = color("selectionColor")
        )
    }

    private fun parseColor(hex: String?): Int? {
        if (hex == null) return null
        val trimmed = hex.trim()
        if (trimmed.isEmpty()) return null
        // 8-digit hex is #RRGGBBAA (CSS / iOS order). Android's Color.parseColor reads
        // 8-digit as #AARRGGBB, so parse it manually to keep both platforms in sync.
        if (trimmed.startsWith("#") && trimmed.length == 9) {
            val value = trimmed.substring(1).toLongOrNull(16) ?: return null
            val r = ((value shr 24) and 0xFF).toInt()
            val g = ((value shr 16) and 0xFF).toInt()
            val b = ((value shr 8) and 0xFF).toInt()
            val a = (value and 0xFF).toInt()
            return Color.argb(a, r, g, b)
        }
        return try {
            Color.parseColor(trimmed)
        } catch (e: IllegalArgumentException) {
            null
        }
    }
}
