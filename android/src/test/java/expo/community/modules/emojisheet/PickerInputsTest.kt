package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class PickerInputsTest {
    @Test
    fun categoryNamesRejectNonStringEntriesInsteadOfCastingUnchecked() {
        assertNull(PickerInputs.categoryNames(null))
        assertNull(PickerInputs.categoryNames("flags"))
        assertNull(PickerInputs.categoryNames(mapOf("flags" to 1.0)))
        assertNull(PickerInputs.categoryNames(mapOf("flags" to "Banderas", "objects" to null)))
        assertNull(PickerInputs.categoryNames(mapOf(1 to "Banderas")))
        assertEquals(emptyMap<String, String>(), PickerInputs.categoryNames(emptyMap<String, String>()))
        val names = PickerInputs.categoryNames(mapOf("flags" to "Banderas", "objects" to "Objetos"))
        assertEquals(mapOf("flags" to "Banderas", "objects" to "Objetos"), names)
        assertEquals("Banderas", EmojiData.displayName("flags", names))
    }

    @Test
    fun negativeRecentLimitsNormalizeToTheStoredValue() {
        assertEquals(PickerInputs.recentLimit(0), PickerInputs.recentLimit(-1))
        assertEquals(0, PickerInputs.recentLimit(Int.MIN_VALUE))
        assertEquals(30, PickerInputs.recentLimit(null))
    }

    @Test
    fun optionDefaultsApplyOnlyWhenTheValueIsMissing() {
        assertEquals(7, PickerInputs.columns())
        assertEquals(32f, PickerInputs.emojiSize())
        assertEquals(30, PickerInputs.recentLimit())
        assertEquals(true, PickerInputs.showSearch())
        assertEquals(true, PickerInputs.showRecents())
        assertEquals(true, PickerInputs.enableSkinTones())
        assertEquals(true, PickerInputs.enableHaptics())
        assertEquals(true, PickerInputs.gestureEnabled())
        assertEquals(false, PickerInputs.enableAnimations())
        assertEquals("top", PickerInputs.categoryBarPosition())

        assertEquals(false, PickerInputs.showSearch(false))
        assertEquals(false, PickerInputs.showRecents(false))
        assertEquals(false, PickerInputs.enableSkinTones(false))
        assertEquals(false, PickerInputs.enableHaptics(false))
        assertEquals(false, PickerInputs.gestureEnabled(false))
        assertEquals(true, PickerInputs.enableAnimations(true))
        assertEquals("bottom", PickerInputs.categoryBarPosition("bottom"))
        assertEquals("sideways", PickerInputs.categoryBarPosition("sideways"))
    }
}
