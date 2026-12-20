import UIKit

// From the repo root on macOS with Xcode, run the UIKit checks via Mac Catalyst.
// support="$(xcrun --sdk macosx --show-sdk-path)/System/iOSSupport"
// xcrun --sdk macosx swiftc -target "$(uname -m)-apple-ios15.1-macabi" \
//   -Fsystem "$support/System/Library/Frameworks" -I "$support/usr/include" -L "$support/usr/lib" \
//   ios/EmojiGridView.swift ios/EmojiGridMetrics.swift ios/EmojiSheetTheme.swift ios/EmojiLabels.swift \
//   ios/EmojiRecents.swift ios/EmojiSkinTonePreferences.swift ios/EmojiSkinTonePicker.swift \
//   ios/SkinTonePopoverRules.swift ios/EmojiSheetGestures.swift ios/PickerInputs.swift \
//   tests/EmojiGridHeaderLayoutTests.swift \
//   -o EmojiGridHeaderLayoutTests
// ./EmojiGridHeaderLayoutTests
struct EmojiItem: Sendable {
    let emoji: String
    let name: String
    let toneTemplate: String?
    let id: String
    let normalizedName: String
    let normalizedKeywords: [String]

    static let skinToneModifiers = ["\u{1F3FB}", "\u{1F3FC}", "\u{1F3FD}", "\u{1F3FE}", "\u{1F3FF}"]
    var toneEnabled: Bool { toneTemplate != nil }

    func applyingSkinTone(_ modifier: String) -> String { emoji }
}

struct EmojiSection: Sendable {
    let title: String
    var data: [EmojiItem]
}

@main
struct EmojiGridHeaderLayoutTests {
    static func main() {
        let items = (0..<70).map { index in
            EmojiItem(
                emoji: "😀", name: "grin \(index)", toneTemplate: nil, id: "grin-\(index)",
                normalizedName: "grin", normalizedKeywords: []
            )
        }
        let header = IndexPath(item: 0, section: 0)
        let kind = UICollectionView.elementKindSectionHeader

        func check(direction: UISemanticContentAttribute, offset: CGFloat) {
            let grid = EmojiGridView(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
            grid.applyLayoutDirection(direction)
            grid.updateSections(
                [EmojiSection(title: "smileys_emotion", data: items), EmojiSection(title: "flags", data: items)],
                categoryNames: [:]
            )
            let collection = grid.subviews.compactMap { $0 as? UICollectionView }.first!
            collection.contentOffset = CGPoint(x: 0, y: offset)
            grid.layoutIfNeeded()
            collection.layoutIfNeeded()

            let headerFrame = collection.layoutAttributesForSupplementaryElement(ofKind: kind, at: header)!.frame
            precondition(headerFrame.minX == 0)
            precondition(headerFrame.width == collection.bounds.width)
            precondition(headerFrame.minY == max(0, offset))

            let itemInset = EmojiGridMetrics.sectionHorizontalInset
            let rtl = UIView.userInterfaceLayoutDirection(for: direction) == .rightToLeft
            if !rtl {
                let leadingItem = collection.cellForItem(at: IndexPath(item: grid.columns * 4, section: 0))!.frame
                precondition(leadingItem.minX == itemInset)
            }

            let view = collection.supplementaryView(forElementKind: kind, at: header)!
            view.layoutIfNeeded()
            let title = view.subviews.compactMap { $0 as? UILabel }.first!
            precondition(view.frame == headerFrame)
            let titleInset = rtl ? view.bounds.width - title.frame.maxX : title.frame.minX
            precondition(titleInset == itemInset + EmojiGridMetrics.headerTitlePadding)
            precondition(title.textAlignment == (rtl ? .right : .left))
        }

        check(direction: .forceLeftToRight, offset: 0)
        check(direction: .forceLeftToRight, offset: 200)
        check(direction: .forceRightToLeft, offset: 0)
        check(direction: .forceRightToLeft, offset: 200)
    }
}
