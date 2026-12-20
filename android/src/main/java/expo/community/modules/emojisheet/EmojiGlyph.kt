package expo.community.modules.emojisheet

import android.graphics.Color
import android.widget.TextView

object EmojiGlyph {
    const val TEXT_COLOR: Int = Color.BLACK

    fun applyOpaqueStyle(view: TextView) {
        view.setTextColor(TEXT_COLOR)
        view.alpha = 1f
    }
}
