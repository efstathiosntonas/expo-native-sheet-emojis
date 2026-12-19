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
        let items = sections.flatMap { $0["data"] as! [[String: Any]] }.map { item in
            (
                emoji: item["emoji"] as! String,
                name: EmojiSearch.normalize(item["name"] as! String),
                keywords: EmojiSearch.normalizedKeywords(item["keywords"] as! [String])
            )
        }

        func translations(_ locale: String) -> [String: [String]] {
            let data = try! Data(contentsOf: root.appendingPathComponent("translations/\(locale).json"))
            return (try! JSONSerialization.jsonObject(with: data) as! [String: [String]]).mapValues(EmojiSearch.normalizedKeywords)
        }

        func results(_ text: String, _ localized: [String: [String]]) -> [(emoji: String, score: Int)] {
            let query = EmojiSearch.normalize(text)
            var scored: [(emoji: String, score: Int)] = []
            for item in items {
                let score = EmojiSearch.score(
                    name: item.name,
                    keywords: item.keywords,
                    localizedKeywords: EmojiSearch.localizedKeywords(for: item.emoji, in: localized),
                    query: query
                )
                if score > 0 { scored.append((item.emoji, score)) }
            }
            scored.sort { $0.score > $1.score }
            return scored
        }

        func score(of emoji: String, in ranked: [(emoji: String, score: Int)]) -> Int? {
            ranked.first { $0.emoji == emoji }?.score
        }

        func rank(of emoji: String, in ranked: [(emoji: String, score: Int)]) -> Int {
            ranked.firstIndex { $0.emoji == emoji }!
        }

        let whale = results("кит", translations("ru"))
        let found = Set(whale.map(\.emoji))
        precondition(found.contains("\u{1F433}") && found.contains("\u{1F40B}"))
        precondition(!found.contains("\u{1FA81}") && !found.contains("\u{1F52A}"))
        precondition(score(of: "\u{1F433}", in: whale) == 80 && score(of: "\u{1F40B}", in: whale) == 80)
        precondition(Set(whale.prefix(2).map(\.emoji)) == ["\u{1F433}", "\u{1F40B}"])
        precondition(score(of: "\u{1F99F}", in: whale) == 30)

        let ice = results("Ice", [:])
        precondition(ice.contains { $0.emoji == "\u{1F368}" && $0.score == 90 })

        let greek = translations("el")
        let apple = results("μήλο", greek)
        precondition(score(of: "\u{1F34E}", in: apple) == 80 && score(of: "\u{1F34F}", in: apple) == 80)
        precondition(score(of: "\u{1F967}", in: apple) == 70)
        precondition(score(of: "\u{1F992}", in: apple) == 30)
        precondition(rank(of: "\u{1F34E}", in: apple) < rank(of: "\u{1F992}", in: apple))
        precondition(rank(of: "\u{1F34F}", in: apple) < rank(of: "\u{1F992}", in: apple))
        precondition(apple[0].score == 80)

        let drinks = results("ποτά", greek)
        let exactDrinks = ["\u{1F377}", "\u{1F378}", "\u{1F379}", "\u{1F37A}", "\u{1F37B}"]
        precondition(exactDrinks.allSatisfy { score(of: $0, in: drinks) == 80 })
        precondition(score(of: "\u{1F612}", in: drinks) == 30 && score(of: "\u{1F99B}", in: drinks) == 30)
        let lastDrink = exactDrinks.map { rank(of: $0, in: drinks) }.max()!
        precondition(lastDrink < rank(of: "\u{1F612}", in: drinks) && lastDrink < rank(of: "\u{1F99B}", in: drinks))

        let hearts = results("Herz", translations("de"))
        let heart = rank(of: "\u{2764}\u{FE0F}", in: hearts)
        precondition(hearts[heart].score == 80)
        precondition(heart < rank(of: "\u{1F1E7}\u{1F1E6}", in: hearts))
        precondition(score(of: "\u{1F1E7}\u{1F1E6}", in: hearts)! < 80)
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
        precondition(whale == 80)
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
        precondition(score("grinning face", ["joy"], ["sonrisa"], query: "sonr") == 70)
        precondition(score("grinning face", ["joy"], ["sonrisa"], query: "sonrisa") == 80)
        precondition(score("grinning face", ["joy"], ["gran sonrisa"], query: "sonr") == 70)
        precondition(score("grinning face", ["joy"], ["sonrisa"], query: "risa") == 30)
        precondition(score("grinning face", ["joy"], ["sonrisa", "risa"], query: "risa") == 80)
        precondition(score("grinning face", ["big-smile"], query: "smi") == 70)
        precondition(score("grinning face", ["joy"], ["herzchen"], query: "herz") > score("flag: bosnia & herzegovina", ["flag"], query: "herz"))
        precondition(score("grinning face", ["joy"], ["herz"], query: "herz") > score("flag: bosnia & herzegovina", ["flag"], ["flagge: bosnien und herzegowina"], query: "herz"))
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
