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
}
