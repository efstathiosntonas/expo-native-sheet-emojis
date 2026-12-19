import Foundation

@main
struct EmojiRecentsTests {
    static func main() {
        let catalog = ["a": "A", "b": "B", "c": "C"]
        var history = EmojiRecents(records: [
            "missing": ["timestamp": 400.0],
            "a": ["count": 20, "dayStamp": 100.0, "timestamp": 200.0] as [String: Any],
            "b": ["count": 1, "dayStamp": 90.0, "timestamp": 300.0] as [String: Any],
        ])
        history.record("c", at: 300)
        precondition(history.items(in: catalog, excluding: [], limit: 3) == ["B", "C", "A"])
        precondition(history.items(in: catalog, excluding: ["b", "c"], limit: 1) == ["A"])
        precondition(history.items(in: catalog, excluding: [], limit: 0).isEmpty)

        var legacy = EmojiRecents(records: ["a": ["count": 7], "b": ["dayStamp": 5.0]])
        precondition(legacy.items(in: catalog, excluding: [], limit: 10) == ["B", "A"])
        legacy.record("a", at: 10)
        let reloaded = EmojiRecents(records: legacy.records)
        precondition(reloaded.items(in: catalog, excluding: [], limit: 10) == ["A", "B"])
        precondition(reloaded.records["a"] as? [String: Double] == ["timestamp": 10])

        let cleared = EmojiRecents(records: nil)
        precondition(cleared.items(in: catalog, excluding: [], limit: 10).isEmpty)
    }
}
