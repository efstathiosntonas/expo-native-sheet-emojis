package expo.community.modules.emojisheet

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextWatcher
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.TextView
import androidx.core.view.AccessibilityDelegateCompat
import androidx.core.view.ViewCompat
import androidx.core.view.accessibility.AccessibilityNodeInfoCompat

@SuppressLint("ViewConstructor")
class EmojiSearchBar(
    context: Context,
    private val onSearchChanged: (query: String) -> Unit,
    private val onFocusChanged: ((Boolean) -> Unit)? = null
) : FrameLayout(context) {

    private val searchIcon: ImageView
    private val editText: EditText
    private val clearButton: TextView
    private val background = GradientDrawable()
    private val handler = Handler(Looper.getMainLooper())
    private val submitSearch = Runnable { onSearchChanged(query) }
    private var currentPlaceholderColor: Int = 0x80000000.toInt()

    val query: String
        get() = editText.text.toString().trim()

    init {
        val metrics = context.resources.displayMetrics
        val density = metrics.density
        val horizontalPadding = (12 * density).toInt()
        val verticalPadding = (8 * density).toInt()
        val barHeight = EmojiSearchBarMetrics.barHeightPx(
            EmojiGridMetrics.glyphPx(EmojiSearchBarMetrics.TEXT_SP, metrics),
            density
        )
        val margin = (12 * density).toInt()
        val cornerRadius = 20 * density
        val iconWidth = (22 * density).toInt()
        val clearSize = EmojiSearchBarMetrics.clearSizePx(
            EmojiGridMetrics.glyphPx(EmojiSearchBarMetrics.CLEAR_GLYPH_SP, metrics),
            density
        )
        val clearMarginEnd = (8 * density).toInt()

        background.cornerRadius = cornerRadius
        setBackground(background)

        setPadding(horizontalPadding, 0, horizontalPadding, 0)

        val lp = LayoutParams(LayoutParams.MATCH_PARENT, barHeight)
        lp.setMargins(margin, verticalPadding, margin, verticalPadding)
        layoutParams = lp

        searchIcon = ImageView(context).apply {
            setImageResource(R.drawable.ic_search)
            scaleType = ImageView.ScaleType.CENTER_INSIDE
            val iconLp = LayoutParams(iconWidth, LayoutParams.MATCH_PARENT)
            layoutParams = iconLp
        }
        addView(searchIcon)

        editText = EditText(context).apply {
            setBackgroundColor(0x00000000)
            hint = EmojiLabels.DEFAULT_SEARCH_HINT
            setSingleLine(true)
            textDirection = View.TEXT_DIRECTION_LOCALE
            textAlignment = View.TEXT_ALIGNMENT_VIEW_START
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            setTextSize(TypedValue.COMPLEX_UNIT_SP, EmojiSearchBarMetrics.TEXT_SP)
            gravity = Gravity.CENTER_VERTICAL or Gravity.START
            setPaddingRelative((4 * density).toInt(), 0, clearSize + clearMarginEnd, 0)
            val etLp = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT)
            etLp.marginStart = iconWidth
            layoutParams = etLp
        }
        addView(editText)

        ViewCompat.setAccessibilityDelegate(editText, object : AccessibilityDelegateCompat() {
            override fun onInitializeAccessibilityNodeInfo(host: View, info: AccessibilityNodeInfoCompat) {
                super.onInitializeAccessibilityNodeInfo(host, info)
                val fallback = EmojiLabels.searchHintFallback(editText.hint) ?: return
                info.hintText = fallback
                // Mirror EditText's empty state without overriding the user's query.
                if (editText.text.isNullOrEmpty()) {
                    info.text = fallback
                    info.isShowingHintText = true
                }
            }
        })

        // Add the clear button after the EditText so it stays on top and wins taps.
        clearButton = TextView(context).apply {
            text = "\u2715"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, EmojiSearchBarMetrics.CLEAR_GLYPH_SP)
            includeFontPadding = false
            gravity = Gravity.CENTER
            visibility = View.GONE
            val clearLp = LayoutParams(clearSize, clearSize).apply {
                gravity = Gravity.CENTER_VERTICAL or Gravity.END
                marginEnd = clearMarginEnd
            }
            layoutParams = clearLp
            contentDescription = EmojiLabels.accessibility("clearSearch", null)
            setOnClickListener { clearSearch() }
        }
        addView(clearButton)

        editText.setOnFocusChangeListener { _, hasFocus ->
            onFocusChanged?.invoke(hasFocus)
        }

        editText.setOnEditorActionListener { _, actionId, event ->
            if (actionId != EditorInfo.IME_ACTION_SEARCH && event?.keyCode != KeyEvent.KEYCODE_ENTER) {
                return@setOnEditorActionListener false
            }
            if (event == null || event.action == KeyEvent.ACTION_DOWN) submitNow()
            true
        }

        editText.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
            override fun afterTextChanged(s: Editable?) {
                updateClearButtonVisibility()
                handler.removeCallbacks(submitSearch)
                handler.postDelayed(submitSearch, 500)
            }
        })
    }

    private fun updateClearButtonVisibility() {
        val hasText = !editText.text.isNullOrEmpty()
        clearButton.visibility = if (hasText) View.VISIBLE else View.GONE
    }

    fun applyTheme(theme: EmojiSheetTheme) {
        val searchTextColor = theme.searchTextColor ?: theme.textColor
        val placeholderTextColor = theme.placeholderTextColor ?: theme.textSecondaryColor
        currentPlaceholderColor = placeholderTextColor

        background.setColor(theme.searchBarBackgroundColor)
        editText.setTextColor(searchTextColor)
        editText.setHintTextColor(placeholderTextColor)
        searchIcon.setColorFilter(placeholderTextColor)
        clearButton.setTextColor(placeholderTextColor)

        theme.selectionColor?.let { selectionColor ->
            editText.highlightColor = selectionColor
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                editText.textCursorDrawable?.mutate()?.setTint(selectionColor)
            }
        }
    }

    fun setClearLabel(text: String) {
        clearButton.contentDescription = text
    }

    fun setHint(text: String?) {
        editText.hint = text ?: EmojiLabels.DEFAULT_SEARCH_HINT
    }

    private fun submitNow() {
        handler.removeCallbacks(submitSearch)
        onSearchChanged(query)
        context.getSystemService(InputMethodManager::class.java)
            ?.hideSoftInputFromWindow(editText.windowToken, 0)
        editText.clearFocus()
    }

    fun clearSearch() {
        editText.text.clear()
        // The text watcher may have just scheduled a debounce for this same reset.
        handler.removeCallbacks(submitSearch)
        onSearchChanged("")
    }

    fun reset() {
        // Removing the editor does not automatically close the IME on Android.
        if (editText.hasFocus()) {
            context.getSystemService(InputMethodManager::class.java)
                ?.hideSoftInputFromWindow(editText.windowToken, 0)
            editText.clearFocus()
        }
        clearSearch()
    }

    override fun onDetachedFromWindow() {
        super.onDetachedFromWindow()
        handler.removeCallbacks(submitSearch)
    }
}
