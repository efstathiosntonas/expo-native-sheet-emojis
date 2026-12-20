import Foundation

enum EmojiGridMetrics {
    static let minimumCellHeight: CGFloat = 48
    static let cellHeightRatio: CGFloat = 1.5
    static let headerHeight: CGFloat = 32
    static let sectionTopInset: CGFloat = 4
    static let sectionBottomInset: CGFloat = 12
    static let sectionHorizontalInset: CGFloat = 8
    static let headerTitlePadding: CGFloat = 4

    static func headerTitleInset(fullWidthHeader: Bool) -> CGFloat {
        fullWidthHeader ? sectionHorizontalInset + headerTitlePadding : headerTitlePadding
    }

    static func cellHeight(for emojiSize: CGFloat) -> CGFloat {
        max(minimumCellHeight, (emojiSize * cellHeightRatio).rounded(.up))
    }

    static func sectionOffset(
        firstItemY: CGFloat,
        topInset: CGFloat,
        bottomInset: CGFloat,
        contentHeight: CGFloat,
        viewportHeight: CGFloat
    ) -> CGFloat {
        let sectionTop = firstItemY - headerHeight - sectionTopInset
        let minOffset = -topInset
        let maxOffset = max(minOffset, contentHeight - viewportHeight + bottomInset)
        return min(max(sectionTop - topInset, minOffset), maxOffset)
    }
}
