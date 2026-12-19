import Foundation

@MainActor
final class EmojiSkinTonePreferences {
    static let shared = EmojiSkinTonePreferences(defaults: .standard)
    private let defaults: UserDefaults
    private var clearGeneration = 0
    private var selectedAfterClear: [String: Int] = [:]
    private(set) var revision = 0

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    func tone(for id: String) -> String? {
        defaults.string(forKey: "EmojiSkinTone_\(id)")
    }

    func save(_ modifier: String?, for id: String) -> Bool {
        let key = "EmojiSkinTone_\(id)"
        // Even a repeated choice must survive a clear that started before the tap.
        if clearGeneration > 0 { selectedAfterClear[key] = clearGeneration }
        guard tone(for: id) != modifier else { return false }
        if let modifier {
            defaults.set(modifier, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
        revision += 1
        return true
    }

    func beginClear() -> Int {
        clearGeneration += 1
        return clearGeneration
    }

    nonisolated static func keys(in defaults: UserDefaults) -> [String] {
        defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("EmojiSkinTone_") }
    }

    func finishClear(_ generation: Int, keys: [String]) -> Bool {
        var changed = false
        for key in keys where (selectedAfterClear[key] ?? 0) < generation {
            guard defaults.object(forKey: key) != nil else { continue }
            defaults.removeObject(forKey: key)
            changed = true
        }
        if changed { revision += 1 }
        return changed
    }
}
