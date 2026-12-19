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
    }
}
