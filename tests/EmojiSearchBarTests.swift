import UIKit

@main
struct EmojiSearchBarTests {
    final class Recorder: EmojiSearchBarDelegate {
        var queries: [String] = []
        func searchBar(_ searchBar: EmojiSearchBar, didChangeText text: String) { queries.append(text) }
        func searchBarDidBeginEditing(_ searchBar: EmojiSearchBar) {}
        func searchBarDidEndEditing(_ searchBar: EmojiSearchBar) {}
    }

    static func textField(in view: UIView) -> UITextField? {
        for subview in view.subviews {
            if let field = subview as? UITextField { return field }
            if let field = textField(in: subview) { return field }
        }
        return nil
    }

    static func type(_ text: String, into bar: EmojiSearchBar, field: UITextField) {
        field.text = text
        bar.perform(NSSelectorFromString("textFieldDidChange"))
    }

    static func wait(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    static func main() {
        let bar = EmojiSearchBar()
        let recorder = Recorder()
        bar.delegate = recorder
        let field = textField(in: bar)!

        type("ca", into: bar, field: field)
        type("cat", into: bar, field: field)
        precondition(recorder.queries.isEmpty)
        precondition(bar.textFieldShouldReturn(field))
        precondition(recorder.queries == ["cat"])
        wait(0.8)
        precondition(recorder.queries == ["cat"])

        type("dog", into: bar, field: field)
        wait(0.8)
        precondition(recorder.queries == ["cat", "dog"])
        precondition(bar.textFieldShouldReturn(field))
        precondition(recorder.queries == ["cat", "dog"])

        type("fox", into: bar, field: field)
        bar.reset()
        precondition(bar.textFieldShouldReturn(field))
        wait(0.8)
        precondition(recorder.queries == ["cat", "dog"])
    }
}
