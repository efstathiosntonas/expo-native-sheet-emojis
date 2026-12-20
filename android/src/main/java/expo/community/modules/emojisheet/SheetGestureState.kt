package expo.community.modules.emojisheet

import com.google.android.material.bottomsheet.BottomSheetBehavior

internal enum class SheetGestureState {
    COMPACT, EXPANDED, MOVING, CLOSING;

    val acceptsInput: Boolean get() = this != CLOSING

    fun protectsGridTouch(startedAtTop: Boolean): Boolean = this == EXPANDED || !startedAtTop

    fun onMaterialState(state: Int, equalStops: Boolean): SheetGestureState {
        if (this == CLOSING) return CLOSING
        return when (state) {
            BottomSheetBehavior.STATE_EXPANDED -> EXPANDED
            BottomSheetBehavior.STATE_HALF_EXPANDED,
            BottomSheetBehavior.STATE_COLLAPSED -> if (equalStops) EXPANDED else COMPACT
            BottomSheetBehavior.STATE_HIDDEN -> CLOSING
            else -> MOVING
        }
    }
}
