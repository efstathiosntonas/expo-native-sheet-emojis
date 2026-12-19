package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class EmojiGridLayoutTest {
    @Test
    fun rebuildingSyncsTheNewSectionAtTheSameVisiblePositionAfterLayout() {
        var firstVisible = 0
        var selected = 1 // The strip preserved Smileys by key when Recents was inserted.
        var headers = listOf(0, 3, 10)
        val sync = GridCategorySync { selected = headers.categoryIndexAt(firstVisible) }
        sync.onRebuild()
        sync.onLayout()
        assertEquals(0, selected)

        firstVisible = 8
        sync.onScrolled()
        assertEquals(1, selected)
        headers = listOf(0, 5, 7)
        sync.onRebuild()
        sync.onLayout()
        assertEquals(2, selected)
    }

    @Test
    fun latestTabOrRebuildRequestOwnsTheNextLayout() {
        var selected = 2
        var firstVisible = 4
        val sync = GridCategorySync { selected = listOf(0, 3, 10).categoryIndexAt(firstVisible) }
        sync.onRebuild()
        sync.onTabScroll()
        sync.onScrolled()
        sync.onLayout()
        assertEquals(2, selected)
        sync.onScrolled()
        assertEquals(1, selected)

        sync.onTabScroll()
        sync.onRebuild()
        // Clearing search schedules a jump to the beginning before layout.
        firstVisible = 0
        sync.onLayout()
        assertEquals(0, selected)
    }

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
