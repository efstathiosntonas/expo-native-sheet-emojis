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
        checkPruning()
        checkOffsets()
        checkTones()
    }

    private static func checkPruning() {
        precondition(EmojiRecents.minimumRetainedCount == 200)
        precondition(EmojiRecents.retainedCount(for: []) == 200)
        precondition(EmojiRecents.retainedCount(for: [(limit: 0, excluded: 0)]) == 200)
        precondition(EmojiRecents.retainedCount(for: [(limit: -5, excluded: -5)]) == 200)
        precondition(EmojiRecents.retainedCount(for: [(limit: 30, excluded: 5), (limit: 10, excluded: 0)]) == 200)
        precondition(EmojiRecents.retainedCount(for: [(limit: 199, excluded: 1)]) == 200)
        precondition(EmojiRecents.retainedCount(for: [(limit: 199, excluded: 2)]) == 201)
        precondition(EmojiRecents.retainedCount(for: [(limit: 250, excluded: 0), (limit: 30, excluded: 2)]) == 250)
        precondition(EmojiRecents.retainedCount(for: [(limit: 30, excluded: 0), (limit: 240, excluded: 15)]) == 255)
        precondition(EmojiRecents.retainedCount(for: [(limit: Int.max, excluded: 3)]) == Int.max)

        var defaultPicker = EmojiRecents(records: nil)
        for index in 0..<260 { defaultPicker.record("d\(index)", at: TimeInterval(index)) }
        defaultPicker.prune(keeping: EmojiRecents.retainedCount(for: [(limit: 30, excluded: 1)]))
        let kept = defaultPicker.orderedIDs()
        precondition(kept.count == 200 && kept.first == "d259" && kept.last == "d60")
        precondition(EmojiRecents.items(from: kept, in: Dictionary(uniqueKeysWithValues: kept.map { ($0, $0) }), excluding: [], limit: 150).count == 150)

        var store = EmojiRecents(records: nil)
        for index in 0..<40 { store.record("e\(index)", at: TimeInterval(index)) }
        store.record("e5", at: 100)
        store.prune(keeping: 3)
        precondition(store.orderedIDs() == ["e5", "e39", "e38"])
        precondition(store.records.count == 3)

        var legacy = EmojiRecents(records: ["old": ["count": 9], "a": ["timestamp": 2.0], "b": ["timestamp": 1.0]])
        legacy.prune(keeping: 2)
        precondition(legacy.orderedIDs() == ["a", "b"])
        legacy.prune(keeping: 5)
        precondition(legacy.orderedIDs() == ["a", "b"])
        legacy.prune(keeping: -1)
        precondition(legacy.records.isEmpty)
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
