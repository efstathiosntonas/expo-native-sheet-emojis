// Compile with the Android module's PickerInputs.kt and run the resulting jar.
package expo.community.modules.emojisheet

fun main() {
    check(PickerInputs.columns() == 7)
    check(PickerInputs.columns(1) == 1)
    check(PickerInputs.columns(100) == 100)
    for (value in listOf(null, Int.MIN_VALUE, 0, 101, Int.MAX_VALUE)) {
        check(PickerInputs.columns(value) == 7)
    }

    check(PickerInputs.emojiSize() == 32f)
    check(PickerInputs.emojiSize(0.5f) == 0.5f)
    for (value in listOf(null, 0f, -1f, Float.NaN, Float.POSITIVE_INFINITY, Float.NEGATIVE_INFINITY)) {
        check(PickerInputs.emojiSize(value) == 32f)
    }

    check(PickerInputs.recentLimit() == 30)
    check(PickerInputs.recentLimit(Int.MIN_VALUE) == 0)
    check(PickerInputs.recentLimit(0) == 0)
    check(PickerInputs.recentLimit(5) == 5)
    check(PickerInputs.recentLimit(null) == 30)
    check(PickerInputs.recentLimit(-1) == PickerInputs.recentLimit(0))

    for (flag in listOf<(Boolean?) -> Boolean>(
        PickerInputs::showSearch, PickerInputs::showRecents, PickerInputs::enableSkinTones,
        PickerInputs::enableHaptics, PickerInputs::gestureEnabled
    )) {
        check(flag(null))
        check(!flag(false))
        check(flag(true))
    }
    check(PickerInputs.showSearch())
    check(PickerInputs.showRecents())
    check(PickerInputs.enableSkinTones())
    check(PickerInputs.enableHaptics())
    check(PickerInputs.gestureEnabled())
    check(!PickerInputs.enableAnimations())
    check(!PickerInputs.enableAnimations(null))
    check(PickerInputs.enableAnimations(true))

    check(PickerInputs.categoryBarPosition() == "top")
    check(PickerInputs.categoryBarPosition(null) == "top")
    check(PickerInputs.categoryBarPosition("bottom") == "bottom")
    check(PickerInputs.categoryBarPosition("sideways") == "sideways")

    check(PickerInputs.categoryNames(null) == null)
    check(PickerInputs.categoryNames("flags") == null)
    check(PickerInputs.categoryNames(mapOf("flags" to 1.0)) == null)
    check(PickerInputs.categoryNames(mapOf("flags" to "Banderas", "objects" to null)) == null)
    check(PickerInputs.categoryNames(mapOf(1 to "Banderas")) == null)
    check(PickerInputs.categoryNames(emptyMap<String, String>()) == emptyMap<String, String>())
    check(PickerInputs.categoryNames(mapOf("flags" to "Banderas")) == mapOf("flags" to "Banderas"))
}
