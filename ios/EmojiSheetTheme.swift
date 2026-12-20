import UIKit

extension UIColor {
    var perceivedBrightness: CGFloat {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard getRed(&red, green: &green, blue: &blue, alpha: &alpha) else {
            var white: CGFloat = 0
            return getWhite(&white, alpha: &alpha) ? white : 1
        }
        return ((red * 299) + (green * 587) + (blue * 114)) / 1000
    }
}

struct EmojiSheetTheme: Equatable {
    let backgroundColor: UIColor
    let searchBarBackgroundColor: UIColor
    let textColor: UIColor
    let textSecondaryColor: UIColor
    let dividerColor: UIColor
    let accentColor: UIColor
    let categoryIconColor: UIColor
    let categoryActiveIconColor: UIColor
    let categoryActiveBackgroundColor: UIColor
    let handleColor: UIColor
    let categoryBarBackgroundColor: UIColor
    let searchTextColor: UIColor?
    let placeholderTextColor: UIColor?
    let selectionColor: UIColor?
    let defaultBackdropOpacity: CGFloat

    init(
        backgroundColor: UIColor,
        searchBarBackgroundColor: UIColor,
        textColor: UIColor,
        textSecondaryColor: UIColor,
        dividerColor: UIColor,
        accentColor: UIColor,
        categoryIconColor: UIColor? = nil,
        categoryActiveIconColor: UIColor? = nil,
        categoryActiveBackgroundColor: UIColor? = nil,
        handleColor: UIColor? = nil,
        categoryBarBackgroundColor: UIColor? = nil,
        searchTextColor: UIColor? = nil,
        placeholderTextColor: UIColor? = nil,
        selectionColor: UIColor? = nil,
        defaultBackdropOpacity: CGFloat = EmojiSheetTheme.lightBackdropOpacity
    ) {
        self.backgroundColor = backgroundColor
        self.searchBarBackgroundColor = searchBarBackgroundColor
        self.textColor = textColor
        self.textSecondaryColor = textSecondaryColor
        self.dividerColor = dividerColor
        self.accentColor = accentColor
        self.categoryIconColor = categoryIconColor ?? textSecondaryColor
        self.categoryActiveIconColor = categoryActiveIconColor ?? accentColor
        self.categoryActiveBackgroundColor = categoryActiveBackgroundColor ?? dividerColor
        self.handleColor = handleColor ?? EmojiSheetTheme.lightHandleColor
        self.categoryBarBackgroundColor = categoryBarBackgroundColor ?? backgroundColor
        self.searchTextColor = searchTextColor
        self.placeholderTextColor = placeholderTextColor
        self.selectionColor = selectionColor
        self.defaultBackdropOpacity = defaultBackdropOpacity
    }

    static let lightBackdropOpacity: CGFloat = 0.22
    static let lightHandleColor = UIColor(white: 0.72, alpha: 1)

    static func named(_ name: String, interfaceStyle: UIUserInterfaceStyle) -> EmojiSheetTheme {
        name == "dark" || (name == "system" && interfaceStyle == .dark) ? .dark : .light
    }

    static let dark = EmojiSheetTheme(
        backgroundColor: UIColor(red: 0.1, green: 0.1, blue: 0.18, alpha: 1),
        searchBarBackgroundColor: UIColor(red: 42 / 255, green: 47 / 255, blue: 57 / 255, alpha: 1),
        textColor: .white,
        textSecondaryColor: UIColor(white: 1, alpha: 0.6),
        dividerColor: UIColor(white: 1, alpha: 0.15),
        accentColor: UIColor(red: 0.918, green: 0.271, blue: 0.471, alpha: 1),
        categoryIconColor: UIColor(white: 1, alpha: 0.5),
        categoryActiveIconColor: UIColor(red: 0.918, green: 0.271, blue: 0.471, alpha: 1),
        categoryActiveBackgroundColor: UIColor(white: 1, alpha: 0.15),
        handleColor: UIColor(white: 0.5, alpha: 1),
        categoryBarBackgroundColor: UIColor(red: 0.1, green: 0.1, blue: 0.18, alpha: 1),
        defaultBackdropOpacity: 0.4
    )

    static let light = EmojiSheetTheme(
        backgroundColor: .white,
        searchBarBackgroundColor: UIColor(red: 0.94, green: 0.94, blue: 0.94, alpha: 1),
        textColor: .black,
        textSecondaryColor: UIColor(white: 0, alpha: 0.5),
        dividerColor: UIColor(red: 0.878, green: 0.878, blue: 0.878, alpha: 1),
        accentColor: UIColor(red: 0.918, green: 0.271, blue: 0.471, alpha: 1),
        categoryIconColor: UIColor(white: 0, alpha: 0.5),
        categoryActiveIconColor: UIColor(red: 0.918, green: 0.271, blue: 0.471, alpha: 1),
        categoryActiveBackgroundColor: UIColor(red: 0.878, green: 0.878, blue: 0.878, alpha: 1),
        handleColor: lightHandleColor,
        categoryBarBackgroundColor: .white
    )

    static func custom(_ values: [String: Any]) -> EmojiSheetTheme {
        func color(_ key: String) -> UIColor? {
            (values[key] as? String).flatMap(parseRGBA).map(UIColor.init(rgba:))
        }
        let base = EmojiSheetTheme.light
        return EmojiSheetTheme(
            backgroundColor: color("backgroundColor") ?? base.backgroundColor,
            searchBarBackgroundColor: color("searchBarBackgroundColor") ?? base.searchBarBackgroundColor,
            textColor: color("textColor") ?? base.textColor,
            textSecondaryColor: color("textSecondaryColor") ?? base.textSecondaryColor,
            dividerColor: color("dividerColor") ?? base.dividerColor,
            accentColor: color("accentColor") ?? base.accentColor,
            categoryIconColor: color("categoryIconColor"),
            categoryActiveIconColor: color("categoryActiveIconColor"),
            categoryActiveBackgroundColor: color("categoryActiveBackgroundColor"),
            handleColor: color("handleColor"),
            categoryBarBackgroundColor: color("categoryBarBackgroundColor"),
            searchTextColor: color("searchTextColor"),
            placeholderTextColor: color("placeholderTextColor"),
            selectionColor: color("selectionColor"),
            defaultBackdropOpacity: backdropOpacity(values["backdropOpacity"]) ?? base.defaultBackdropOpacity
        )
    }

    static func parseRGBA(_ value: String) -> UInt32? {
        let hex = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard hex.hasPrefix("#") else { return nil }
        let digits = hex.dropFirst()
        guard digits.count == 6 || digits.count == 8,
              digits.allSatisfy({ $0.isASCII && $0.isHexDigit }),
              let parsed = UInt32(digits, radix: 16)
        else { return nil }
        return digits.count == 6 ? (parsed << 8) | 0xFF : parsed
    }

    static func backdropOpacity(_ value: Any?) -> CGFloat? {
        guard let opacity = value as? Double, opacity.isFinite else { return nil }
        return CGFloat(min(max(opacity, 0), 1))
    }

    static func sheetInterfaceStyle(presenterWindow: UIView?) -> UIUserInterfaceStyle {
        presenterWindow?.overrideUserInterfaceStyle ?? .unspecified
    }
}

extension UIColor {
    convenience init(rgba: UInt32) {
        self.init(
            red: CGFloat((rgba >> 24) & 0xFF) / 255,
            green: CGFloat((rgba >> 16) & 0xFF) / 255,
            blue: CGFloat((rgba >> 8) & 0xFF) / 255,
            alpha: CGFloat(rgba & 0xFF) / 255
        )
    }
}
