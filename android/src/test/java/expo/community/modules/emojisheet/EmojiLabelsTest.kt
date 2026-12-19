package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class EmojiLabelsTest {
    @Test
    fun blankVisualOverridesRetainAccessibleNames() {
        val key = "smileys_emotion"
        for (blank in listOf("", " \n\t", "\u00a0")) {
            val title = EmojiData.displayName(key, mapOf(key to blank))
            assertEquals(blank, title)
            assertEquals("Smileys & Emotion", EmojiLabels.category(key, title))
            assertEquals("Search emoji", EmojiLabels.searchHintFallback(blank))
        }
    }

    @Test
    fun missingAndTranslatedNamesUseTheNormalDefaultsOrTranslation() {
        val key = "people_body"
        assertEquals("People & Body", EmojiLabels.category(key, EmojiData.displayName(key)))
        assertEquals("Personnes", EmojiLabels.category(key, "Personnes"))
        assertNull(EmojiLabels.searchHintFallback("Rechercher"))
        assertNull(EmojiLabels.searchHintFallback(EmojiLabels.DEFAULT_SEARCH_HINT))
    }
}
