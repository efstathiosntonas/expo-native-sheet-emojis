import Foundation

@main
enum EmojiTranslationsTests {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("EmojiTranslationsTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let module = root.appendingPathComponent("Module")
        let translations = module.appendingPathComponent("EmojiSheetTranslations.bundle")
        let app = root.appendingPathComponent("App")
        try FileManager.default.createDirectory(at: translations, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)

        func write(_ json: String, _ name: String, in directory: URL) throws {
            try json.write(to: directory.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
        try write(#"{"😀": ["Grinning", "  "], "🇹🇭": ["ธง"]}"#, "th.json", in: translations)
        try write(#"{"😀": ["Lächeln"]}"#, "de.json", in: translations)
        try write("notes", "README.txt", in: translations)
        try write(#"{"😀": ["Sourire", "grinning"]}"#, "fr.json", in: app)
        try write(#"{"😀": ["Hello"]}"#, "en.json", in: app)
        try write(#"{"greeting": "Hello"}"#, "es.json", in: app)
        let plist = try PropertyListSerialization.data(
            fromPropertyList: [EmojiTranslations.localesKey: ["fr", "es", "missing", "../App/en"]],
            format: .xml,
            options: 0
        )
        try plist.write(to: app.appendingPathComponent("Info.plist"))

        guard let moduleBundle = Bundle(url: module), let appBundle = Bundle(url: app) else {
            preconditionFailure("test bundles must load")
        }
        let urls = EmojiTranslations.fileURLs(moduleBundle: moduleBundle, appBundle: appBundle)
        let names = urls.map { "\($0.deletingLastPathComponent().lastPathComponent)/\($0.lastPathComponent)" }
        precondition(
            names == [
                "EmojiSheetTranslations.bundle/de.json",
                "EmojiSheetTranslations.bundle/th.json",
                "App/fr.json",
                "App/es.json",
            ],
            "\(names)"
        )
        precondition(EmojiTranslations.fileURLs(moduleBundle: appBundle, appBundle: moduleBundle).isEmpty)

        var calls = 0
        let keywords = EmojiTranslations.keywords(from: urls) { term in
            calls += 1
            return term.trimmingCharacters(in: .whitespaces).lowercased()
        }
        precondition(calls == 6, "\(calls)")
        precondition(keywords.keys.sorted() == ["🇹🇭", "😀"], "\(keywords)")
        precondition(keywords["😀"] == ["lächeln", "grinning", "sourire"], "\(keywords)")
        precondition(keywords["🇹🇭"] == ["ธง"], "\(keywords)")
    }
}
