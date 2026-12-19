package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class EmojiGridLayoutTest {
    @Test
    fun headerLookupHandlesEmptyResultsAndTheLastSection() {
        assertEquals(-1, emptyList<Int>().categoryIndexAt(0))
        assertEquals(0, listOf(0).categoryIndexAt(1800))
        val positions = listOf(0, 7, 42)
        assertEquals(0, positions.categoryIndexAt(6))
        assertEquals(1, positions.categoryIndexAt(7))
        assertEquals(2, positions.categoryIndexAt(44))
    }

    @Test
    fun incomingHeaderPushesThePinnedTitleAndShrinksItsHitArea() {
        val bounds = StickyHeaderBounds()
        assertEquals(0, bounds.update(height = 44, nextTop = 80))
        assertTrue(bounds.contains(43f))
        assertFalse(bounds.contains(44f))
        assertEquals(-28, bounds.update(height = 44, nextTop = 16))
        assertTrue(bounds.contains(0f))
        assertTrue(bounds.contains(15.9f))
        assertFalse(bounds.contains(16f))
        assertEquals(0, bounds.update(height = 44, nextTop = null))
        assertTrue(bounds.contains(32f))
        bounds.clear()
        assertFalse(bounds.contains(0f))
    }

    @Test
    fun keycapExclusionsCompareByTheirEffectiveIds() {
        val legacy = EmojiData.effectiveExclusions(setOf("keycap", "wave"))
        assertEquals(setOf("keycap", "keycap_asterisk", "wave"), legacy)
        assertEquals(legacy, EmojiData.effectiveExclusions(listOf("wave", "keycap", "wave").toSet()))
        assertEquals(legacy, EmojiData.effectiveExclusions(setOf("wave", "keycap_asterisk", "keycap")))
        assertEquals(setOf("keycap_asterisk"), EmojiData.effectiveExclusions(setOf("keycap_asterisk")))
        assertTrue(EmojiData.effectiveExclusions(emptySet()).isEmpty())
    }

    @Test
    fun resultTitleUsesThePublicKeyAndRestoresTheDefault() {
        val names = mapOf("search_results" to "Résultats")
        assertEquals("Résultats", EmojiData.displayName("search_results", names))
        assertEquals("Search Results", EmojiData.displayName("search_results", null))
    }
}
