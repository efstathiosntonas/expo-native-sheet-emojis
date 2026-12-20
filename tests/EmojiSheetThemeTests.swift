import UIKit

// From the repo root on macOS with Xcode, run the UIKit checks via Mac Catalyst.
// support="$(xcrun --sdk macosx --show-sdk-path)/System/iOSSupport"
// xcrun --sdk macosx swiftc -target "$(uname -m)-apple-ios15.1-macabi" \
//   -Fsystem "$support/System/Library/Frameworks" -I "$support/usr/include" -L "$support/usr/lib" \
//   ios/EmojiSheetTheme.swift tests/EmojiSheetThemeTests.swift -o EmojiSheetThemeTests
// ./EmojiSheetThemeTests
@main
struct EmojiSheetThemeTests {
    static func main() {
        let light = EmojiSheetTheme.named("light", interfaceStyle: .dark)
        let dark = EmojiSheetTheme.named("dark", interfaceStyle: .light)
        precondition(light.categoryIconColor == UIColor(white: 0, alpha: 0.5))
        precondition(dark.categoryIconColor == UIColor(white: 1, alpha: 0.5))
        precondition(light == .named("system", interfaceStyle: .light))
        precondition(light == .named("system", interfaceStyle: .unspecified))
        precondition(dark == .named("system", interfaceStyle: .dark))
        precondition(light.searchBarBackgroundColor != dark.searchBarBackgroundColor)

        let icon = UIColor(white: 0.2, alpha: 0.25)
        let custom = EmojiSheetTheme(
            backgroundColor: light.backgroundColor,
            searchBarBackgroundColor: light.searchBarBackgroundColor,
            textColor: light.textColor,
            textSecondaryColor: light.textSecondaryColor,
            dividerColor: light.dividerColor,
            accentColor: light.accentColor,
            categoryIconColor: icon
        )
        precondition(custom.categoryIconColor == icon)
        precondition(custom.textSecondaryColor == light.textSecondaryColor)
        precondition(custom != light)

        checkColourParsing()
        checkPresetsMatchExportedPalettes()
        checkCustomFallbacks()
        checkSheetInterfaceStyle()
    }

    static let lightPreset: [String: Any] = [
        "backgroundColor": "#FFFFFFFF",
        "searchBarBackgroundColor": "#F0F0F0FF",
        "textColor": "#000000FF",
        "textSecondaryColor": "#00000080",
        "accentColor": "#EA4578FF",
        "dividerColor": "#E0E0E0FF",
        "categoryIconColor": "#00000080",
        "categoryActiveIconColor": "#EA4578FF",
        "categoryActiveBackgroundColor": "#E0E0E0FF",
        "handleColor": "#B8B8B8FF",
        "categoryBarBackgroundColor": "#FFFFFFFF",
        "backdropOpacity": 0.22,
    ]

    static let darkPreset: [String: Any] = [
        "backgroundColor": "#1A1A2EFF",
        "searchBarBackgroundColor": "#2A2F39FF",
        "textColor": "#FFFFFFFF",
        "textSecondaryColor": "#FFFFFF99",
        "accentColor": "#EA4578FF",
        "dividerColor": "#FFFFFF26",
        "categoryIconColor": "#FFFFFF80",
        "categoryActiveIconColor": "#EA4578FF",
        "categoryActiveBackgroundColor": "#FFFFFF26",
        "handleColor": "#808080FF",
        "categoryBarBackgroundColor": "#1A1A2EFF",
        "backdropOpacity": 0.4,
    ]

    static func rgba(_ color: UIColor) -> [CGFloat] {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        precondition(color.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        return [red, green, blue, alpha]
    }

    static func same(_ lhs: UIColor, _ rhs: UIColor) -> Bool {
        zip(rgba(lhs), rgba(rhs)).allSatisfy { abs($0 - $1) <= 1.0 / 255 + 0.000_001 }
    }

    static func same(_ lhs: EmojiSheetTheme, _ rhs: EmojiSheetTheme) -> Bool {
        let colours: [KeyPath<EmojiSheetTheme, UIColor>] = [
            \.backgroundColor, \.searchBarBackgroundColor, \.textColor, \.textSecondaryColor,
            \.dividerColor, \.accentColor, \.categoryIconColor, \.categoryActiveIconColor,
            \.categoryActiveBackgroundColor, \.handleColor, \.categoryBarBackgroundColor,
        ]
        return colours.allSatisfy { same(lhs[keyPath: $0], rhs[keyPath: $0]) }
            && lhs.searchTextColor == nil && rhs.searchTextColor == nil
            && lhs.placeholderTextColor == nil && rhs.placeholderTextColor == nil
            && lhs.selectionColor == nil && rhs.selectionColor == nil
            && lhs.defaultBackdropOpacity == rhs.defaultBackdropOpacity
    }

    static func checkColourParsing() {
        precondition(EmojiSheetTheme.parseRGBA("#EA4578") == 0xEA45_78FF)
        precondition(EmojiSheetTheme.parseRGBA("#ea457880") == 0xEA45_7880)
        precondition(EmojiSheetTheme.parseRGBA(" #FFFFFF26\n") == 0xFFFF_FF26)
        for invalid in ["", "#", "#FFF", "#1234567", "#123456789", "#GGGGGG", "#+12345", "#-1234567", "red", "FFFFFF", "#１２３４５６"] {
            precondition(EmojiSheetTheme.parseRGBA(invalid) == nil, invalid)
        }
        precondition(same(UIColor(rgba: 0x00_00_00_80), UIColor(white: 0, alpha: 0.5)))
        precondition(EmojiSheetTheme.backdropOpacity(0.0) == 0)
        precondition(EmojiSheetTheme.backdropOpacity(1.0) == 1)
        precondition(EmojiSheetTheme.backdropOpacity(1.5) == 1)
        precondition(EmojiSheetTheme.backdropOpacity(-1.0) == 0)
        precondition(EmojiSheetTheme.backdropOpacity(Double.nan) == nil)
        precondition(EmojiSheetTheme.backdropOpacity("0.5") == nil)
        precondition(EmojiSheetTheme.backdropOpacity(nil) == nil)
    }

    static func checkPresetsMatchExportedPalettes() {
        precondition(same(EmojiSheetTheme.custom(lightPreset), .light))
        precondition(same(EmojiSheetTheme.custom(darkPreset), .dark))
        precondition(EmojiSheetTheme.light.defaultBackdropOpacity == 0.22)
        precondition(EmojiSheetTheme.dark.defaultBackdropOpacity == 0.4)
    }

    static func checkCustomFallbacks() {
        precondition(same(EmojiSheetTheme.custom([:]), .light))
        let partial = EmojiSheetTheme.custom([
            "backgroundColor": "#102030FF",
            "textSecondaryColor": "#40506070",
            "accentColor": "#708090FF",
            "dividerColor": "#A0B0C0FF",
            "searchTextColor": "#01020304",
            "handleColor": "red",
        ])
        precondition(same(partial.categoryBarBackgroundColor, UIColor(rgba: 0x1020_30FF)))
        precondition(same(partial.categoryIconColor, UIColor(rgba: 0x4050_6070)))
        precondition(same(partial.categoryActiveIconColor, UIColor(rgba: 0x7080_90FF)))
        precondition(same(partial.categoryActiveBackgroundColor, UIColor(rgba: 0xA0B0_C0FF)))
        precondition(same(partial.handleColor, EmojiSheetTheme.lightHandleColor))
        precondition(partial.searchTextColor.map { same($0, UIColor(rgba: 0x0102_0304)) } == true)
        precondition(partial.placeholderTextColor == nil)
        precondition(partial.defaultBackdropOpacity == 0.22)
        precondition(EmojiSheetTheme.custom(["backdropOpacity": 0.0]).defaultBackdropOpacity == 0)
    }

    static func checkSheetInterfaceStyle() {
        precondition(EmojiSheetTheme.sheetInterfaceStyle(presenterWindow: nil) == .unspecified)
        let presenter = UIView(frame: .zero)
        precondition(EmojiSheetTheme.sheetInterfaceStyle(presenterWindow: presenter) == .unspecified)
        presenter.overrideUserInterfaceStyle = .light
        precondition(EmojiSheetTheme.sheetInterfaceStyle(presenterWindow: presenter) == .light)
        presenter.overrideUserInterfaceStyle = .dark
        precondition(EmojiSheetTheme.sheetInterfaceStyle(presenterWindow: presenter) == .dark)
    }
}
