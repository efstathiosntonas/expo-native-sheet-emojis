package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SheetMotionTest {
    @Test
    fun gridPullUsesTheSameDensityIndependentCutoffsAsIos() {
        assertFalse(GridPullRelease.dismisses(distance = 399f, velocity = 1399f, sheetHeight = 800f, density = 1f))
        assertTrue(GridPullRelease.dismisses(distance = 400f, velocity = 0f, sheetHeight = 800f, density = 1f))
        assertTrue(GridPullRelease.dismisses(distance = 10f, velocity = 1400f, sheetHeight = 800f, density = 1f))
        assertFalse(GridPullRelease.dismisses(distance = 336f, velocity = 0f, sheetHeight = 800f, density = 1f))
        assertTrue(GridPullRelease.dismisses(distance = 1f, velocity = 0f, sheetHeight = 0f, density = 1f))
        assertFalse(GridPullRelease.dismisses(distance = 0f, velocity = 0f, sheetHeight = 0f, density = 1f))
    }

    @Test
    fun gridPullCutoffsDoNotDependOnScreenDensity() {
        for (density in listOf(1f, 2f, 2.75f, 3.5f)) {
            val sheetHeight = 800f * density
            assertFalse(GridPullRelease.dismisses(10f * density, 1399f * density, sheetHeight, density))
            assertTrue(GridPullRelease.dismisses(10f * density, 1400f * density, sheetHeight, density))
            assertFalse(GridPullRelease.dismisses(399f * density, 0f, sheetHeight, density))
            assertTrue(GridPullRelease.dismisses(400f * density, 0f, sheetHeight, density))
        }
        assertFalse(GridPullRelease.dismisses(10f, 1500f, 800f, density = 3f))
        assertTrue(GridPullRelease.dismisses(10f, 1500f, 800f, density = 0f))
    }

    @Test
    fun restingSheetClipsContentToTheVisibleArea() {
        val inset = SheetBottomInset.resolve(
            sheetTop = 1000,
            expandedTop = 100,
            contentBottom = 2000,
            visibleBottom = 1900,
            contentHeight = 2000,
            moving = false
        )
        assertEquals(SheetBottomInset(1100, 0), inset)
    }

    @Test
    fun movingSheetKeepsOneLayoutAndLiftsTheBottomBarInstead() {
        val frames = (1000 downTo 100 step 50).map { top ->
            SheetBottomInset.resolve(
                sheetTop = top,
                expandedTop = 100,
                contentBottom = 2000,
                visibleBottom = 1900,
                contentHeight = 2000,
                moving = true
            )
        }
        assertEquals(setOf(200), frames.map { it.padding }.toSet())
        for ((index, frame) in frames.withIndex()) {
            val top = 1000 - index * 50
            val resting = SheetBottomInset.resolve(top, 100, 2000, 1900, 2000, moving = false)
            assertEquals(resting.padding, frame.padding + frame.lift)
        }
        assertEquals(0, frames.last().lift)
    }

    @Test
    fun movingSheetNeverLiftsBelowZeroOrPadsBeyondTheContent() {
        val above = SheetBottomInset.resolve(50, 100, 2000, 1900, 2000, moving = true)
        assertEquals(SheetBottomInset(150, 0), above)
        val hidden = SheetBottomInset.resolve(2500, 100, 2000, 1900, 2000, moving = true)
        assertEquals(200, hidden.padding)
        assertEquals(1800, hidden.lift)
        val tiny = SheetBottomInset.resolve(1000, 100, 2000, 1900, 0, moving = false)
        assertEquals(SheetBottomInset(0, 0), tiny)
    }
}
