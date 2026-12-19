package expo.community.modules.emojisheet

internal object EmojiLabels {
    const val DEFAULT_SEARCH_HINT = "Search emoji"

    fun category(key: String, title: String): String = title.ifBlank { EmojiData.displayName(key) }

    fun searchHintFallback(hint: CharSequence?): String? = DEFAULT_SEARCH_HINT.takeIf { hint.isNullOrBlank() }
}
