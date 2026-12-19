package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Test
import java.util.Locale

class EmojiSearchTest {
    private fun score(name: String, keywords: List<String>, query: String, localized: List<String> = emptyList()) =
        EmojiSearch.score(name, keywords, query) { localized }

    @Test
    fun normalizationIgnoresTheDefaultLocale() {
        val previous = Locale.getDefault()
        try {
            Locale.setDefault(Locale.forLanguageTag("tr-TR"))
            assertEquals("\u0131ce", "Ice".lowercase(Locale.getDefault()))
            assertEquals("ice", EmojiData.normalizeSearchText("Ice"))
            assertEquals("ice cream", EmojiData.normalizeSearchText("  ICE Cream "))
            assertEquals("istanbul", EmojiData.normalizeSearchText("\u0130stanbul"))
            assertEquals("cafe", EmojiData.normalizeSearchText("Café"))
            assertEquals(90, score(EmojiData.normalizeSearchText("ice cream"), emptyList(), EmojiData.normalizeSearchText("Ice")))
        } finally {
            Locale.setDefault(previous)
        }
    }

    @Test
    fun nonLatinQueriesMatchOnlyLocalizedKeywords() {
        val query = EmojiData.normalizeSearchText("кит")
        assertEquals("кит", query)
        assertEquals(0, score("kite", listOf("kite", "fly", "soar"), query, listOf("воздушный змей")))
        assertEquals(0, score("kitchen knife", listOf("kitchen", "knife"), query, listOf("нож")))
        assertEquals(10, score("spouting whale", listOf("whale", "spouting"), query, listOf("кит", "фонтан")))
    }

    @Test
    fun scoreLevelsKeepTheirPriority() {
        assertEquals(100, score("cat", listOf("pet"), "cat"))
        assertEquals(90, score("cat face", listOf("pet"), "cat"))
        assertEquals(80, score("grinning face", listOf("happy", "smile"), "smile"))
        assertEquals(80, score("grinning face", listOf("smiley", "smile"), "smile"))
        assertEquals(70, score("grinning face", listOf("smiling"), "smi"))
        assertEquals(70, score("grinning face", listOf("unsmiling", "smiling"), "smi"))
        assertEquals(70, score("grinning face", listOf("smiling", "unsmiling"), "smi"))
        assertEquals(50, score("grinning face", listOf("joy"), "face"))
        assertEquals(30, score("grinning face", listOf("joyful"), "oyf"))
        assertEquals(10, score("grinning face", listOf("joy"), "sonr", listOf("sonrisa")))
        assertEquals(0, score("grinning face", listOf("joy"), "xyz", listOf("sonrisa")))
        assertEquals(0, score("grinning face", listOf("joy"), "", listOf("sonrisa")))
    }

    @Test
    fun localizedKeywordsAreLookedUpOnlyWhenNeeded() {
        var lookups = 0
        assertEquals(100, EmojiSearch.score("cat", emptyList(), "cat") { lookups += 1; emptyList() })
        assertEquals(0, lookups)
        assertEquals(10, EmojiSearch.score("cat", emptyList(), "gato") { lookups += 1; listOf("gato") })
        assertEquals(1, lookups)
    }

    @Test
    fun localizedKeywordLookupIgnoresVariationSelectors() {
        val keywords = mapOf("\u2764" to listOf("corazon"), "\uD83D\uDE00" to listOf("sonrisa"))
        assertEquals(listOf("corazon"), EmojiSearch.localizedKeywords("\u2764\uFE0F", keywords))
        assertEquals(listOf("sonrisa"), EmojiSearch.localizedKeywords("\uD83D\uDE00", keywords))
        assertEquals(emptyList<String>(), EmojiSearch.localizedKeywords("\uD83D\uDE01", keywords))
    }
}
