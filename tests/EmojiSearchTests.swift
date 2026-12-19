import Foundation

@main
struct EmojiSearchTests {
    static func main() {
        checkLocaleIndependentNormalization()
        checkNoTransliteration()
        checkScoreLevels()
        checkLocalizedKeywordLookup()
        checkCatalog()
    }

    private static func checkCatalog() {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalogData = try! Data(contentsOf: root.appendingPathComponent("ios/emojis.json"))
        let sections = try! JSONSerialization.jsonObject(with: catalogData) as! [[String: Any]]
        let items = sections.flatMap { $0["data"] as! [[String: Any]] }
        let ruData = try! Data(contentsOf: root.appendingPathComponent("translations/ru.json"))
        let ru = (try! JSONSerialization.jsonObject(with: ruData) as! [String: [String]]).mapValues(EmojiSearch.normalizedKeywords)

        func results(_ text: String) -> [(emoji: String, score: Int)] {
            let query = EmojiSearch.normalize(text)
            return items.compactMap { item -> (emoji: String, score: Int)? in
                let emoji = item["emoji"] as! String
                let score = EmojiSearch.score(
                    name: EmojiSearch.normalize(item["name"] as! String),
                    keywords: EmojiSearch.normalizedKeywords(item["keywords"] as! [String]),
                    localizedKeywords: EmojiSearch.localizedKeywords(for: emoji, in: ru),
                    query: query
                )
                return score > 0 ? (emoji, score) : nil
            }
        }

        let whale = results("кит")
        let found = Set(whale.map(\.emoji))
        precondition(found.contains("\u{1F433}") && found.contains("\u{1F40B}"))
        precondition(!found.contains("\u{1FA81}") && !found.contains("\u{1F52A}"))
        precondition(whale.allSatisfy { $0.score == 10 })

        let ice = results("Ice")
        precondition(ice.contains { $0.emoji == "\u{1F368}" && $0.score == 90 })
    }

    private static func checkLocaleIndependentNormalization() {
        UserDefaults.standard.setVolatileDomain(["AppleLocale": "tr_TR", "AppleLanguages": ["tr-TR"]], forName: UserDefaults.argumentDomain)
        precondition(Locale.current.identifier.hasPrefix("tr"), "expected a Turkish current locale, got \(Locale.current.identifier)")
        precondition("Ice".lowercased(with: .current) == "\u{0131}ce")
        precondition(EmojiSearch.normalize("Ice") == "ice")
        precondition(EmojiSearch.normalize("  ICE Cream ") == "ice cream")
        precondition(EmojiSearch.normalize("\u{0130}stanbul") == "istanbul")
        precondition(EmojiSearch.normalize("Café") == "cafe")
        precondition(EmojiSearch.normalize("\u{FF29}\u{FF43}\u{FF45}") == "ice")
        precondition(EmojiSearch.score(name: EmojiSearch.normalize("ice cream"), keywords: [], localizedKeywords: [], query: EmojiSearch.normalize("Ice")) == 90)
    }

    private static func checkNoTransliteration() {
        let query = EmojiSearch.normalize("кит")
        precondition(query == "кит")
        let kite = EmojiSearch.score(name: "kite", keywords: ["kite", "fly", "soar"], localizedKeywords: ["воздушный змей"], query: query)
        let knife = EmojiSearch.score(name: "kitchen knife", keywords: ["kitchen", "knife"], localizedKeywords: ["нож"], query: query)
        let whale = EmojiSearch.score(name: "spouting whale", keywords: ["whale", "spouting"], localizedKeywords: ["кит", "фонтан"], query: query)
        precondition(kite == 0)
        precondition(knife == 0)
        precondition(whale == 10)
    }

    private static func checkScoreLevels() {
        func score(_ name: String, _ keywords: [String], _ localized: [String] = [], query: String) -> Int {
            EmojiSearch.score(name: name, keywords: keywords, localizedKeywords: localized, query: query)
        }
        precondition(score("cat", ["pet"], query: "cat") == 100)
        precondition(score("cat face", ["pet"], query: "cat") == 90)
        precondition(score("grinning face", ["happy", "smile"], query: "smile") == 80)
        precondition(score("grinning face", ["smiley", "smile"], query: "smile") == 80)
        precondition(score("grinning face", ["smiling"], query: "smi") == 70)
        precondition(score("grinning face", ["unsmiling", "smiling"], query: "smi") == 70)
        precondition(score("grinning face", ["smiling", "unsmiling"], query: "smi") == 70)
        precondition(score("grinning face", ["joy"], query: "face") == 50)
        precondition(score("grinning face", ["joyful"], query: "oyf") == 30)
        precondition(score("grinning face", ["joy"], ["sonrisa"], query: "sonr") == 10)
        precondition(score("grinning face", ["joy"], ["sonrisa"], query: "xyz") == 0)
        precondition(score("grinning face", ["joy"], ["sonrisa"], query: "") == 0)
    }

    private static func checkLocalizedKeywordLookup() {
        let dict = ["\u{2764}": ["corazon"], "\u{1F600}": ["sonrisa"]]
        precondition(EmojiSearch.localizedKeywords(for: "\u{2764}\u{FE0F}", in: dict) == ["corazon"])
        precondition(EmojiSearch.localizedKeywords(for: "\u{1F600}", in: dict) == ["sonrisa"])
        precondition(EmojiSearch.localizedKeywords(for: "\u{1F601}", in: dict).isEmpty)
        precondition(Set(EmojiSearch.normalizedKeywords(["Smile", "smile ", "", "SMÍLE"])) == ["smile"])
    }
}
