import UIKit

@main
struct EmojiCategoryStripTests {
    static func main() {
        let theme = EmojiSheetTheme.dark
        let strip = EmojiCategoryStrip(frame: .zero)
        strip.applyTheme(theme)
        precondition(strip.backgroundColor == theme.categoryBarBackgroundColor)
        precondition(!divider(of: strip).isHidden)

        strip.isFloating = true
        precondition(strip.backgroundColor == .clear)
        precondition(divider(of: strip).isHidden)

        strip.applyTheme(.light)
        precondition(strip.backgroundColor == .clear)
        precondition(divider(of: strip).isHidden)

        strip.isFloating = false
        precondition(strip.backgroundColor == EmojiSheetTheme.light.categoryBarBackgroundColor)
        precondition(!divider(of: strip).isHidden)
        precondition(divider(of: strip).backgroundColor == EmojiSheetTheme.light.dividerColor)
    }

    static func divider(of strip: EmojiCategoryStrip) -> UIView {
        let lines = strip.subviews.filter { !($0 is UICollectionView) }
        precondition(lines.count == 1)
        return lines[0]
    }
}
