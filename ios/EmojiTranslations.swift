import Foundation

enum EmojiTranslations {
    static let localesKey = "ExpoNativeSheetEmojisSearchLocales"
    static let resourceBundleName = "EmojiSheetTranslations"

    static func fileURLs(moduleBundle: Bundle, appBundle: Bundle) -> [URL] {
        fileURLs(
            moduleBundle: moduleBundle,
            appBundle: appBundle,
            locales: appBundle.object(forInfoDictionaryKey: localesKey) as? [String] ?? []
        )
    }

    static func fileURLs(moduleBundle: Bundle, appBundle: Bundle, locales: [String]) -> [URL] {
        var urls: [URL] = []
        if let url = moduleBundle.url(forResource: resourceBundleName, withExtension: "bundle"),
           let bundled = Bundle(url: url)?.urls(forResourcesWithExtension: "json", subdirectory: nil) {
            urls += bundled.sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
        for locale in locales where isLocaleName(locale) {
            if let url = appBundle.url(forResource: locale, withExtension: "json") {
                urls.append(url)
            }
        }
        return urls
    }

    static func keywords(from urls: [URL], normalize: (String) -> String) -> [String: [String]] {
        var merged: [String: [String]] = [:]
        for url in urls {
            guard let data = try? Data(contentsOf: url),
                  let dict = try? JSONSerialization.jsonObject(with: data) as? [String: [String]]
            else { continue }
            for (emoji, terms) in dict {
                let values = terms.map(normalize).filter { !$0.isEmpty }
                if !values.isEmpty {
                    merged[emoji, default: []].append(contentsOf: values)
                }
            }
        }
        return merged.mapValues { terms in
            var seen = Set<String>()
            return terms.filter { seen.insert($0).inserted }
        }
    }

    private static func isLocaleName(_ name: String) -> Bool {
        !name.isEmpty && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }
}
