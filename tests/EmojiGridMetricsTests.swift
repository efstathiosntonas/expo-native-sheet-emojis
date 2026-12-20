import Foundation

// From the repository root:
// swiftc ios/EmojiGridMetrics.swift tests/EmojiGridMetricsTests.swift -o EmojiGridMetricsTests && ./EmojiGridMetricsTests
@main
enum EmojiGridMetricsTests {
    static func main() {
        precondition(EmojiGridMetrics.cellHeight(for: 32) == 48)
        precondition(EmojiGridMetrics.cellHeight(for: 12) == 48)
        precondition(EmojiGridMetrics.cellHeight(for: 44) == 66)
        precondition(EmojiGridMetrics.cellHeight(for: 64) == 96)
        precondition(EmojiGridMetrics.cellHeight(for: 33.1) == 50)
        for size: CGFloat in [1, 20, 32, 40, 44, 50, 72, 120] {
            precondition(EmojiGridMetrics.cellHeight(for: size) >= size * 1.5)
        }

        func offset(_ firstItemY: CGFloat, top: CGFloat = 0, bottom: CGFloat = 0, content: CGFloat = 5000, viewport: CGFloat = 600) -> CGFloat {
            EmojiGridMetrics.sectionOffset(
                firstItemY: firstItemY, topInset: top, bottomInset: bottom,
                contentHeight: content, viewportHeight: viewport
            )
        }
        precondition(EmojiGridMetrics.headerTitleInset(fullWidthHeader: false) == EmojiGridMetrics.headerTitlePadding)
        precondition(
            EmojiGridMetrics.headerTitleInset(fullWidthHeader: true)
                == EmojiGridMetrics.sectionHorizontalInset + EmojiGridMetrics.headerTitleInset(fullWidthHeader: false)
        )

        let headerAndInset = EmojiGridMetrics.headerHeight + EmojiGridMetrics.sectionTopInset
        precondition(offset(headerAndInset) == 0)
        precondition(offset(1000) == 1000 - headerAndInset)
        precondition(offset(1000, top: 20) == 1000 - headerAndInset - 20)
        precondition(offset(10, top: 20) == -20)
        precondition(offset(4900) == 4400)
        precondition(offset(4900, bottom: 60) == 4460)
        precondition(offset(300, content: 200) == 0)
    }
}
