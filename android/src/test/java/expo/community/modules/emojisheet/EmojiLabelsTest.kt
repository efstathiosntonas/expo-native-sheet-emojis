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

    @Test
    fun screenReaderStringsDefaultToEnglish() {
        assertEquals("Dismiss emoji sheet", EmojiLabels.accessibility("dismissSheet", null))
        assertEquals("Double tap to dismiss.", EmojiLabels.accessibility("dismissSheetHint", emptyMap<String, String>()))
        assertEquals("Hold to select skin tone", EmojiLabels.accessibility("skinToneHint", null))
        assertEquals("Clear search", EmojiLabels.accessibility("clearSearch", null))
        assertEquals(
            listOf(
                "Default skin tone",
                "Light skin tone",
                "Medium-light skin tone",
                "Medium skin tone",
                "Medium-dark skin tone",
                "Dark skin tone"
            ),
            EmojiLabels.SKIN_TONE_KEYS.map { EmojiLabels.accessibility(it, null) }
        )
        assertEquals(6, EmojiLabels.SKIN_TONE_KEYS.toSet().size)
    }

    @Test
    fun translatedScreenReaderStringsOverrideOnlyTheirKeys() {
        val french = mapOf(
            "dismissSheet" to "Fermer le sélecteur",
            "skinToneHint" to "Maintenir pour choisir le teint",
            "skinToneDark" to "Teint foncé"
        )
        assertEquals("Fermer le sélecteur", EmojiLabels.accessibility("dismissSheet", french))
        assertEquals("Maintenir pour choisir le teint", EmojiLabels.accessibility("skinToneHint", french))
        assertEquals("Teint foncé", EmojiLabels.accessibility("skinToneDark", french))
        assertEquals("Clear search", EmojiLabels.accessibility("clearSearch", french))
    }

    @Test
    fun blankOrMalformedScreenReaderStringsFallBack() {
        for (blank in listOf("", " \n\t", "\u00a0")) {
            assertEquals("Clear search", EmojiLabels.accessibility("clearSearch", mapOf("clearSearch" to blank)))
        }
        assertEquals("Clear search", EmojiLabels.accessibility("clearSearch", mapOf("clearSearch" to null)))
        assertEquals("Clear search", EmojiLabels.accessibility("clearSearch", mapOf("clearSearch" to 3)))
    }
}
