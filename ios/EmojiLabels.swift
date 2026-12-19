import Foundation

enum EmojiLabels {
    static let defaultSearchPlaceholder = "Search emoji"
    static let defaultCategoryNames = [
        "smileys_emotion": "Smileys & Emotion",
        "people_body": "People & Body",
        "animals_nature": "Animals & Nature",
        "food_drink": "Food & Drink",
        "travel_places": "Travel & Places",
        "activities": "Activities",
        "objects": "Objects",
        "symbols": "Symbols",
        "flags": "Flags",
        "frequently_used": "Frequently Used",
        "search_results": "Search Results",
    ]

    static func category(_ key: String, names: [String: String]) -> String {
        if let name = names[key], !name.allSatisfy(\.isWhitespace) { return name }
        return defaultCategoryNames[key] ?? key.replacingOccurrences(of: "_", with: " ").capitalized
    }

    static func searchLabel(for placeholder: String) -> String? {
        placeholder.allSatisfy(\.isWhitespace) ? defaultSearchPlaceholder : nil
    }

    static let skinToneKeys = [
        "skinToneDefault",
        "skinToneLight",
        "skinToneMediumLight",
        "skinToneMedium",
        "skinToneMediumDark",
        "skinToneDark",
    ]

    static let defaultAccessibilityStrings = [
        "dismissSheet": "Dismiss emoji sheet",
        "dismissSheetHint": "Double-tap to dismiss.",
        "skinToneHint": "Hold to select skin tone",
        "clearSearch": "Clear search",
        "skinToneDefault": "Default skin tone",
        "skinToneLight": "Light skin tone",
        "skinToneMediumLight": "Medium-light skin tone",
        "skinToneMedium": "Medium skin tone",
        "skinToneMediumDark": "Medium-dark skin tone",
        "skinToneDark": "Dark skin tone",
    ]

    static func accessibility(_ key: String, strings: [String: String]) -> String {
        if let value = strings[key], !value.allSatisfy(\.isWhitespace) { return value }
        return defaultAccessibilityStrings[key] ?? ""
    }
}
