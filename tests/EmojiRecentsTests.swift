import Foundation

// From the repository root:
// swiftc ios/EmojiRecents.swift ios/EmojiSkinTonePreferences.swift tests/EmojiRecentsTests.swift -o EmojiRecentsTests && ./EmojiRecentsTests
@main
struct EmojiRecentsTests {
    @MainActor
    static func main() {
        let catalog = ["a": "A", "b": "B", "c": "C"]
        var history = EmojiRecents(records: [
            "missing": ["timestamp": 400.0],
            "a": ["count": 20, "dayStamp": 100.0, "timestamp": 200.0] as [String: Any],
            "b": ["count": 1, "dayStamp": 90.0, "timestamp": 300.0] as [String: Any],
        ])
        history.record("c", at: 300)
        let ids = history.orderedIDs()
        precondition(EmojiRecents.items(from: ids, in: catalog, excluding: [], limit: 3) == ["B", "C", "A"])
        precondition(EmojiRecents.items(from: ids, in: catalog, excluding: ["b", "c"], limit: 1) == ["A"])
        precondition(EmojiRecents.items(from: ids, in: ["c": 3], excluding: [], limit: 1) == [3])
        precondition(EmojiRecents.items(from: ids, in: catalog, excluding: [], limit: 0).isEmpty)

        var legacy = EmojiRecents(records: ["a": ["count": 7], "b": ["dayStamp": 5.0]])
        precondition(EmojiRecents.items(from: legacy.orderedIDs(), in: catalog, excluding: [], limit: 10) == ["B", "A"])
        legacy.record("a", at: 10)
        let reloaded = EmojiRecents(records: legacy.records)
        precondition(EmojiRecents.items(from: reloaded.orderedIDs(), in: catalog, excluding: [], limit: 10) == ["A", "B"])
        precondition(reloaded.records["a"] as? [String: Double] == ["timestamp": 10])

        let cleared = EmojiRecents(records: nil)
        precondition(EmojiRecents.items(from: cleared.orderedIDs(), in: catalog, excluding: [], limit: 10).isEmpty)
        checkOffsets()
        checkTones()
    }

    private static func checkOffsets() {
        func offset(_ y: CGFloat, _ change: CGFloat, viewingRecents: Bool = false) -> CGFloat {
            EmojiRecents.adjustedOffset(y, heightChange: change, viewingRecents: viewingRecents, minimum: 0, maximum: 1000)
        }
        precondition(offset(220, -288, viewingRecents: true) == 0)
        precondition(offset(288, -288) == 0)
        precondition(offset(488, -288) == 200)
        precondition(offset(0, -288, viewingRecents: true) == 0)
        precondition(offset(0, 96) == 0)
        precondition(offset(88, 96) == 184)
        precondition(offset(88, 48, viewingRecents: true) == 88)
        precondition(offset(400, 0) == 400)
    }

    @MainActor
    private static func checkTones() {
        let suite = "EmojiRecentsTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("other", forKey: "unrelated")
        defaults.set("🏻", forKey: "EmojiSkinTone_legacy")
        let tones = EmojiSkinTonePreferences(defaults: defaults)
        precondition(tones.tone(for: "legacy") == "🏻")
        precondition(tones.save("🏽", for: "a"))
        let before = tones.revision
        let first = tones.beginClear()
        let keys = EmojiSkinTonePreferences.keys(in: defaults)
        precondition(!tones.save("🏽", for: "a"))
        precondition(tones.revision == before)
        precondition(tones.finishClear(first, keys: keys))
        precondition(tones.tone(for: "legacy") == nil && tones.tone(for: "a") == "🏽")
        precondition(tones.revision == before + 1)

        let second = tones.beginClear()
        precondition(tones.save("🏿", for: "b"))
        let third = tones.beginClear()
        precondition(!tones.save("🏽", for: "a"))
        let overlapping = EmojiSkinTonePreferences.keys(in: defaults)
        precondition(tones.finishClear(third, keys: overlapping))
        precondition(!tones.finishClear(second, keys: overlapping))
        precondition(tones.tone(for: "a") == "🏽" && tones.tone(for: "b") == nil)
        precondition(tones.save(nil, for: "a"))
        let resetRevision = tones.revision
        precondition(!tones.finishClear(tones.beginClear(), keys: EmojiSkinTonePreferences.keys(in: defaults)))
        precondition(tones.revision == resetRevision && defaults.string(forKey: "unrelated") == "other")
    }
}
