import Foundation

enum EmojiToneRefresh: Equatable {
    case none
    case item(String)
    case visible

    static func scope(revision: Int, previous: Int, changedID: String?) -> EmojiToneRefresh {
        guard revision != previous else { return .none }
        if revision == previous + 1, let changedID { return .item(changedID) }
        return .visible
    }

    static func isStale(cellRevision: Int, bulkRevision: Int) -> Bool {
        cellRevision < bulkRevision
    }
}

@MainActor
final class EmojiSkinTonePreferences {
    static let shared = EmojiSkinTonePreferences(defaults: .standard)
    nonisolated static let keyPrefix = "EmojiSkinTone_"
    private let defaults: UserDefaults
    private var clearGeneration = 0
    private var selectedAfterClear: [String: Int] = [:]
    private var cachedTones: [String: String?] = [:]
    private(set) var revision = 0

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    nonisolated static func key(for id: String) -> String {
        keyPrefix + id
    }

    func tone(for id: String) -> String? {
        if let cached = cachedTones[id] { return cached }
        let stored = defaults.string(forKey: Self.key(for: id))
        cachedTones.updateValue(stored, forKey: id)
        return stored
    }

    func save(_ modifier: String?, for id: String) -> Bool {
        let key = Self.key(for: id)
        // Even a repeated choice must survive a clear that started before the tap.
        if clearGeneration > 0 { selectedAfterClear[key] = clearGeneration }
        guard tone(for: id) != modifier else { return false }
        if let modifier {
            defaults.set(modifier, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
        cachedTones.updateValue(modifier, forKey: id)
        revision += 1
        return true
    }

    func beginClear() -> Int {
        clearGeneration += 1
        return clearGeneration
    }

    nonisolated static func keys(in defaults: UserDefaults) -> [String] {
        defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(keyPrefix) }
    }

    func finishClear(_ generation: Int, keys: [String]) -> Bool {
        var changed = false
        for key in keys where (selectedAfterClear[key] ?? 0) < generation {
            guard defaults.object(forKey: key) != nil else { continue }
            defaults.removeObject(forKey: key)
            cachedTones.updateValue(nil, forKey: String(key.dropFirst(Self.keyPrefix.count)))
            changed = true
        }
        if changed { revision += 1 }
        return changed
    }
}
