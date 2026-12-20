import Foundation

// From the repository root:
// swiftc ios/EmojiSkinTonePreferences.swift tests/EmojiSkinTonePreferencesTests.swift -o EmojiSkinTonePreferencesTests && ./EmojiSkinTonePreferencesTests
@main
struct EmojiSkinTonePreferencesTests {
    @MainActor
    static func main() {
        checkRefreshScope()
        checkStoredKeys()
        checkCachedLookups()
    }

    private static func checkRefreshScope() {
        precondition(EmojiToneRefresh.scope(revision: 3, previous: 3, changedID: "a") == .none)
        precondition(EmojiToneRefresh.scope(revision: 3, previous: 3, changedID: nil) == .none)
        precondition(EmojiToneRefresh.scope(revision: 4, previous: 3, changedID: "a") == .item("a"))
        precondition(EmojiToneRefresh.scope(revision: 4, previous: 3, changedID: nil) == .visible)
        precondition(EmojiToneRefresh.scope(revision: 5, previous: 3, changedID: "a") == .visible)
        precondition(EmojiToneRefresh.isStale(cellRevision: 2, bulkRevision: 3))
        precondition(!EmojiToneRefresh.isStale(cellRevision: 3, bulkRevision: 3))
        precondition(!EmojiToneRefresh.isStale(cellRevision: 4, bulkRevision: 3))
    }

    @MainActor
    private static func checkStoredKeys() {
        let suite = "EmojiSkinTonePreferencesTests.keys." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(EmojiSkinTonePreferences.key(for: "waving_hand") == "EmojiSkinTone_waving_hand")
        defaults.set("\u{1F3FD}", forKey: "EmojiSkinTone_saved")
        let tones = EmojiSkinTonePreferences(defaults: defaults)
        precondition(tones.tone(for: "saved") == "\u{1F3FD}")
        precondition(tones.save("\u{1F3FF}", for: "new"))
        precondition(defaults.string(forKey: "EmojiSkinTone_new") == "\u{1F3FF}")
        precondition(Set(EmojiSkinTonePreferences.keys(in: defaults)) == ["EmojiSkinTone_saved", "EmojiSkinTone_new"])
    }

    @MainActor
    private static func checkCachedLookups() {
        let suite = "EmojiSkinTonePreferencesTests.cache." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let tones = EmojiSkinTonePreferences(defaults: defaults)
        precondition(tones.tone(for: "a") == nil)
        precondition(tones.save("\u{1F3FB}", for: "a"))
        precondition(tones.tone(for: "a") == "\u{1F3FB}")
        precondition(!tones.save("\u{1F3FB}", for: "a"))
        precondition(tones.save(nil, for: "a"))
        precondition(tones.tone(for: "a") == nil)
        precondition(defaults.object(forKey: "EmojiSkinTone_a") == nil)

        precondition(tones.save("\u{1F3FC}", for: "b"))
        precondition(tones.tone(for: "b") == "\u{1F3FC}")
        let generation = tones.beginClear()
        precondition(tones.finishClear(generation, keys: EmojiSkinTonePreferences.keys(in: defaults)))
        precondition(tones.tone(for: "b") == nil)
        precondition(tones.save("\u{1F3FC}", for: "b"))
        precondition(tones.tone(for: "b") == "\u{1F3FC}")
    }
}
