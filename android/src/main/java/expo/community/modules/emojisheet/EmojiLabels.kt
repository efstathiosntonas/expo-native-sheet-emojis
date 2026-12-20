package expo.community.modules.emojisheet

internal object EmojiLabels {
    const val DEFAULT_SEARCH_HINT = "Search emoji"

    val SKIN_TONE_KEYS = listOf(
        "skinToneDefault",
        "skinToneLight",
        "skinToneMediumLight",
        "skinToneMedium",
        "skinToneMediumDark",
        "skinToneDark"
    )

    val DEFAULT_ACCESSIBILITY_STRINGS = mapOf(
        "dismissSheet" to "Dismiss emoji sheet",
        "dismissSheetHint" to "Double tap to dismiss.",
        "skinToneHint" to "Hold to select skin tone",
        "clearSearch" to "Clear search",
        "skinToneDefault" to "Default skin tone",
        "skinToneLight" to "Light skin tone",
        "skinToneMediumLight" to "Medium-light skin tone",
        "skinToneMedium" to "Medium skin tone",
        "skinToneMediumDark" to "Medium-dark skin tone",
        "skinToneDark" to "Dark skin tone"
    )

    fun category(key: String, title: String): String = title.ifBlank { EmojiData.displayName(key) }

    fun searchHintFallback(hint: CharSequence?): String? = DEFAULT_SEARCH_HINT.takeIf { hint.isNullOrBlank() }

    fun accessibility(key: String, strings: Map<String, *>?): String =
        (strings?.get(key) as? String)?.takeIf { it.isNotBlank() } ?: DEFAULT_ACCESSIBILITY_STRINGS[key].orEmpty()
}
