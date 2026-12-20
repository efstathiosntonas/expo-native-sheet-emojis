// Compile with ios/PickerInputs.swift and run the resulting executable.
import Foundation

@main
enum PickerInputsTests {
    static func main() {
        precondition(PickerInputs.columns() == 7)
        precondition(PickerInputs.columns(1) == 1)
        precondition(PickerInputs.columns(100) == 100)
        for value in [nil, Int.min, 0, 101, Int.max] {
            precondition(PickerInputs.columns(value) == 7)
        }

        precondition(PickerInputs.emojiSize() == 32)
        precondition(PickerInputs.emojiSize(0.5) == 0.5)
        for value: CGFloat? in [nil, 0, -1, .nan, .infinity, -.infinity] {
            precondition(PickerInputs.emojiSize(value) == 32)
        }

        precondition(PickerInputs.recentLimit() == 30)
        precondition(PickerInputs.recentLimit(Int.min) == 0)
        precondition(PickerInputs.recentLimit(0) == 0)
        precondition(PickerInputs.recentLimit(5) == 5)
        precondition(PickerInputs.recentLimit(nil) == 30)

        for flag in [
            PickerInputs.showSearch, PickerInputs.showRecents, PickerInputs.enableSkinTones,
            PickerInputs.enableHaptics, PickerInputs.gestureEnabled,
        ] {
            precondition(flag(nil) == true)
            precondition(flag(false) == false)
            precondition(flag(true) == true)
        }
        precondition(PickerInputs.showSearch() == true)
        precondition(PickerInputs.showRecents() == true)
        precondition(PickerInputs.enableSkinTones() == true)
        precondition(PickerInputs.enableHaptics() == true)
        precondition(PickerInputs.gestureEnabled() == true)
        precondition(PickerInputs.enableAnimations() == false)
        precondition(PickerInputs.enableAnimations(nil) == false)
        precondition(PickerInputs.enableAnimations(true) == true)

        precondition(PickerInputs.categoryBarPosition() == "top")
        precondition(PickerInputs.categoryBarPosition(nil) == "top")
        precondition(PickerInputs.categoryBarPosition("bottom") == "bottom")
        precondition(PickerInputs.categoryBarPosition("sideways") == "sideways")
    }
}
