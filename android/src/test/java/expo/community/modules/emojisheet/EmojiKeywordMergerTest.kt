package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Test

class EmojiKeywordMergerTest {
    @Test
    fun mergesLocalesInOrderWithoutBlankOrDuplicateKeywords() {
        val merger = EmojiKeywordMerger(EmojiData::normalizeSearchText)
        merger.add("😀", "Grinning")
        merger.add("😀", "  ")
        merger.add("😀", "grinning")
        merger.add("😀", "Sonrisa")
        merger.add("❤️", "Corazón")
        merger.add("🫥", " ")

        val result = merger.result()

        assertEquals(listOf("grinning", "sonrisa"), result["😀"])
        assertEquals(listOf("corazon"), result["❤️"])
        assertFalse(result.containsKey("🫥"))
    }

    @Test
    fun normalizesEachDistinctKeywordOnceAndSharesTheResult() {
        val calls = mutableMapOf<String, Int>()
        val merger = EmojiKeywordMerger { keyword ->
            calls[keyword] = (calls[keyword] ?: 0) + 1
            EmojiData.normalizeSearchText(keyword)
        }
        for (emoji in listOf("🇫🇷", "🇩🇪", "🇪🇸")) {
            merger.add(emoji, "Flag")
            merger.add(emoji, "Drapeau")
        }

        val result = merger.result()

        assertEquals(mapOf("Flag" to 1, "Drapeau" to 1), calls)
        assertEquals(listOf("flag", "drapeau"), result["🇩🇪"])
        assertSame(result["🇫🇷"]!![0], result["🇪🇸"]!![0])
    }
}
