package expo.community.modules.emojisheet

import com.google.android.material.bottomsheet.BottomSheetBehavior
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SheetGestureStateTest {
    @Test
    fun scrolledGridOwnsTheFirstMoveEvenAtTheLowerStop() {
        assertTrue(SheetGestureState.COMPACT.protectsGridTouch(startedAtTop = false))
        assertFalse(SheetGestureState.COMPACT.protectsGridTouch(startedAtTop = true))
        assertTrue(SheetGestureState.EXPANDED.protectsGridTouch(startedAtTop = true))
        assertTrue(SheetGestureState.EXPANDED.protectsGridTouch(startedAtTop = false))
    }

    @Test
    fun equalStopsAllowScrollingOnlyAfterMaterialSettles() {
        val initial = SheetGestureState.COMPACT
        for (lower in listOf(BottomSheetBehavior.STATE_HALF_EXPANDED, BottomSheetBehavior.STATE_COLLAPSED)) {
            assertEquals(SheetGestureState.EXPANDED, initial.onMaterialState(lower, equalStops = true))
            assertEquals(SheetGestureState.COMPACT, initial.onMaterialState(lower, equalStops = false))
        }
        for (equalStops in listOf(true, false)) {
            val expanded = initial.onMaterialState(BottomSheetBehavior.STATE_EXPANDED, equalStops)
            assertEquals(SheetGestureState.EXPANDED, expanded)
            val dragging = expanded.onMaterialState(BottomSheetBehavior.STATE_DRAGGING, equalStops)
            assertEquals(SheetGestureState.MOVING, dragging)
            val settling = dragging.onMaterialState(BottomSheetBehavior.STATE_SETTLING, equalStops)
            assertEquals(SheetGestureState.MOVING, settling)
            assertTrue(settling.acceptsInput)
            assertEquals(expanded, settling.onMaterialState(BottomSheetBehavior.STATE_EXPANDED, equalStops))
        }
    }

    @Test
    fun closingBlocksInputEvenIfALateCallbackReportsAnExpandedSheet() {
        val closing = SheetGestureState.CLOSING
        assertFalse(closing.acceptsInput)
        assertFalse(closing.onMaterialState(BottomSheetBehavior.STATE_EXPANDED, equalStops = true).acceptsInput)
        val hidden = SheetGestureState.EXPANDED.onMaterialState(BottomSheetBehavior.STATE_HIDDEN, equalStops = false)
        assertFalse(hidden.acceptsInput)
        assertTrue(SheetGestureState.COMPACT.acceptsInput)
    }
}
