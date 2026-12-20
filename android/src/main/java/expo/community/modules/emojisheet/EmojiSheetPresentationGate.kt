package expo.community.modules.emojisheet

internal object EmojiSheetPresentationGate {
    enum class Decision { PRESENT, REPLACE, REJECT }

    fun decide(hasCurrent: Boolean, isClosing: Boolean, isAttached: Boolean): Decision = when {
        !hasCurrent -> Decision.PRESENT
        isClosing || !isAttached -> Decision.REPLACE
        else -> Decision.REJECT
    }
}
