import UIKit

protocol EmojiGridViewDelegate: AnyObject {
    func gridView(_ gridView: EmojiGridView, didSelectEmoji emoji: String, item: EmojiItem, toneChanged: Bool)
    func gridView(_ gridView: EmojiGridView, didScrollToSectionAt index: Int)
}

@MainActor
protocol EmojiSheetGestureDelegate: AnyObject {
    var canPullSheet: Bool { get }
    func handleGridGesture(_ gesture: EmojiGridDrag.Gesture)
}

class EmojiGridView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    weak var delegate: EmojiGridViewDelegate?
    weak var sheetGestureDelegate: EmojiSheetGestureDelegate?

    var columns: Int = PickerInputs.columns() {
        didSet { if columns != oldValue { rebuildLayout() } }
    }
    var emojiSize: CGFloat = PickerInputs.emojiSize() {
        didSet {
            guard emojiSize != oldValue else { return }
            if EmojiGridMetrics.cellHeight(for: emojiSize) != EmojiGridMetrics.cellHeight(for: oldValue) {
                rebuildLayout()
            }
            refreshVisibleCells()
        }
    }
    var enableSkinTones: Bool = PickerInputs.enableSkinTones() {
        didSet {
            guard enableSkinTones != oldValue else { return }
            if !enableSkinTones { dismissSkinTonePicker() }
            refreshVisibleCells()
        }
    }
    var enableHaptics: Bool = PickerInputs.enableHaptics()
    var enableAnimations: Bool = PickerInputs.enableAnimations()
    var accessibilityStrings: [String: String] = [:] {
        didSet {
            guard accessibilityStrings != oldValue else { return }
            dismissSkinTonePicker()
            collectionView.reloadData()
        }
    }

    private lazy var selectionFeedback = UISelectionFeedbackGenerator()
    private lazy var impactFeedbackMedium = UIImpactFeedbackGenerator(style: .medium)

    private var sections: [EmojiSection] = []
    private var categoryNames: [String: String] = [:]
    private var currentTheme: EmojiSheetTheme = .light
    private var headerTextAlignment: NSTextAlignment = .left
    private var collectionView: UICollectionView!
    private var skinTonePicker: EmojiSkinTonePicker?
    private var toneRevision = 0
    private var bulkToneRevision = 0
    private var isScrollingProgrammatically = false
    private var sheetDrag = EmojiGridDrag()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupCollectionView()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupCollectionView() {
        let layout = createLayout()
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.alwaysBounceVertical = true
        collectionView.delaysContentTouches = false
        collectionView.showsVerticalScrollIndicator = true
        collectionView.register(EmojiCell.self, forCellWithReuseIdentifier: "EmojiCell")
        collectionView.register(
            SectionHeaderView.self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: "SectionHeader"
        )
        collectionView.keyboardDismissMode = .none
        collectionView.panGestureRecognizer.addTarget(self, action: #selector(handlePullEnd(_:)))
        addSubview(collectionView)

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    private func createLayout() -> UICollectionViewCompositionalLayout {
        let cols = columns
        let height = EmojiGridMetrics.cellHeight(for: emojiSize)

        let itemSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0 / CGFloat(cols)),
            heightDimension: .absolute(height)
        )
        let item = NSCollectionLayoutItem(layoutSize: itemSize)

        let groupSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0),
            heightDimension: .absolute(height)
        )
        let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])

        let section = NSCollectionLayoutSection(group: group)
        section.contentInsets = NSDirectionalEdgeInsets(
            top: EmojiGridMetrics.sectionTopInset,
            leading: EmojiGridMetrics.sectionHorizontalInset,
            bottom: EmojiGridMetrics.sectionBottomInset,
            trailing: EmojiGridMetrics.sectionHorizontalInset
        )

        let headerSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0),
            heightDimension: .absolute(EmojiGridMetrics.headerHeight)
        )
        let header = NSCollectionLayoutBoundarySupplementaryItem(
            layoutSize: headerSize,
            elementKind: UICollectionView.elementKindSectionHeader,
            alignment: .top
        )
        header.pinToVisibleBounds = true
        section.boundarySupplementaryItems = [header]
        if SectionHeaderView.spansFullWidth, #available(iOS 16.0, *) {
            section.supplementaryContentInsetsReference = .none
        }

        return UICollectionViewCompositionalLayout { _, _ in section }
    }

    private func rebuildLayout() {
        collectionView.setCollectionViewLayout(createLayout(), animated: false)
        collectionView.layoutIfNeeded()
        syncActiveSection()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        syncActiveSection()
    }

    private func refreshVisibleCells() {
        let paths = collectionView.indexPathsForVisibleItems
        guard !paths.isEmpty else { return }
        UIView.performWithoutAnimation {
            collectionView.reconfigureItems(at: paths)
        }
    }

    func updateSections(_ newSections: [EmojiSection], categoryNames: [String: String]) {
        dismissSkinTonePicker()
        isScrollingProgrammatically = false
        toneRevision = EmojiSkinTonePreferences.shared.revision
        bulkToneRevision = toneRevision
        self.sections = newSections
        self.categoryNames = categoryNames
        UIView.performWithoutAnimation {
            collectionView.collectionViewLayout.invalidateLayout()
            collectionView.reloadData()
            collectionView.layoutIfNeeded()
        }
    }

    // Only the leading section changes. The rest of the catalog keeps its cells and scroll position.
    func updateRecents(_ items: [EmojiItem]) -> [String]? {
        let hadRecents = sections.first?.title == "frequently_used"
        let hasRecents = !items.isEmpty
        let previous = hadRecents ? sections[0].data : []
        guard !previous.elementsEqual(items, by: { $0.id == $1.id }) else { return nil }
        dismissSkinTonePicker()

        collectionView.layoutIfNeeded()
        let oldOffset = collectionView.contentOffset.y
        let oldHeight = collectionView.contentSize.height
        let minOffset = -collectionView.adjustedContentInset.top
        let viewingRecents = hadRecents && collectionView.indexPathsForVisibleItems.min()?.section == 0
        isScrollingProgrammatically = false
        let first = IndexSet(integer: 0)
        UIView.performWithoutAnimation {
            collectionView.performBatchUpdates { [self] in
                if hadRecents && hasRecents {
                    sections[0].data = items
                    collectionView.reloadSections(first)
                } else if hasRecents {
                    sections.insert(EmojiSection(title: "frequently_used", data: items), at: 0)
                    collectionView.insertSections(first)
                } else {
                    sections.removeFirst()
                    collectionView.deleteSections(first)
                }
            }
            collectionView.layoutIfNeeded()
            let maxOffset = collectionView.contentSize.height - collectionView.bounds.height
                + collectionView.adjustedContentInset.bottom
            collectionView.contentOffset.y = EmojiRecents.adjustedOffset(
                oldOffset, heightChange: collectionView.contentSize.height - oldHeight,
                viewingRecents: viewingRecents, minimum: minOffset, maximum: maxOffset
            )
        }
        return hadRecents == hasRecents ? nil : sections.map { $0.title }
    }

    func refreshSkinTones(for id: String? = nil) {
        let scope = EmojiToneRefresh.scope(revision: EmojiSkinTonePreferences.shared.revision, previous: toneRevision, changedID: id)
        toneRevision = EmojiSkinTonePreferences.shared.revision
        let affected: [IndexPath]
        switch scope {
        case .none:
            return
        case .item(let changedID):
            affected = sections.enumerated().flatMap { section, group in
                group.data.indices.lazy
                    .filter { group.data[$0].toneEnabled && group.data[$0].id == changedID }
                    .map { IndexPath(item: $0, section: section) }
            }
        case .visible:
            bulkToneRevision = toneRevision
            affected = collectionView.indexPathsForVisibleItems.filter { path in
                sections.indices.contains(path.section)
                    && sections[path.section].data.indices.contains(path.item)
                    && sections[path.section].data[path.item].toneEnabled
            }
        }
        dismissSkinTonePicker()
        if !affected.isEmpty {
            UIView.performWithoutAnimation { collectionView.reconfigureItems(at: affected) }
        }
    }

    func applyTheme(_ theme: EmojiSheetTheme) {
        collectionView.indicatorStyle = indicatorStyle(for: theme)
        guard theme != currentTheme else { return }
        dismissSkinTonePicker()
        currentTheme = theme
        collectionView.reloadData()
    }

    func applyLayoutDirection(_ attribute: UISemanticContentAttribute) {
        semanticContentAttribute = attribute
        collectionView.semanticContentAttribute = attribute
        headerTextAlignment = UIView.userInterfaceLayoutDirection(for: attribute) == .rightToLeft
            ? .right
            : .left
        collectionView.collectionViewLayout.invalidateLayout()
        collectionView.reloadData()
    }

    private func indicatorStyle(for theme: EmojiSheetTheme) -> UIScrollView.IndicatorStyle {
        let backgroundBrightness = theme.backgroundColor.resolvedColor(with: traitCollection).perceivedBrightness
        return backgroundBrightness < 0.5 ? .white : .black
    }

    func scrollToSection(_ index: Int) {
        guard index < sections.count, !sections[index].data.isEmpty else { return }
        dismissSkinTonePicker()
        let indexPath = IndexPath(item: 0, section: index)
        if let itemAttributes = collectionView.layoutAttributesForItem(at: indexPath) {
            let target = EmojiGridMetrics.sectionOffset(
                firstItemY: itemAttributes.frame.origin.y,
                topInset: collectionView.adjustedContentInset.top,
                bottomInset: collectionView.adjustedContentInset.bottom,
                contentHeight: collectionView.contentSize.height,
                viewportHeight: collectionView.bounds.height
            )
            let shouldAnimate = abs(collectionView.contentOffset.y - target) > 0.5
            isScrollingProgrammatically = shouldAnimate
            collectionView.setContentOffset(CGPoint(x: 0, y: target), animated: shouldAnimate)
        }
    }

    func scrollToTop() {
        dismissSkinTonePicker()
        isScrollingProgrammatically = false
        let topOffset = CGPoint(x: 0, y: -collectionView.adjustedContentInset.top)
        collectionView.setContentOffset(topOffset, animated: false)
    }

    func setBottomContentInset(_ inset: CGFloat) {
        collectionView.contentInset.bottom = inset
        collectionView.verticalScrollIndicatorInsets.bottom = inset
    }

    var systemBottomInset: CGFloat {
        collectionView.adjustedContentInset.bottom - collectionView.contentInset.bottom
    }

    // MARK: - Skin Tone Helpers

    private func displayEmoji(for item: EmojiItem) -> String {
        guard item.toneEnabled, let modifier = EmojiSkinTonePreferences.shared.tone(for: item.id) else {
            return item.emoji
        }
        return item.applyingSkinTone(modifier)
    }

    // MARK: - UICollectionViewDataSource

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        return sections.count
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return sections[section].data.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "EmojiCell", for: indexPath) as! EmojiCell
        configure(cell, at: indexPath)
        return cell
    }

    private func configure(_ cell: EmojiCell, at indexPath: IndexPath) {
        let item = sections[indexPath.section].data[indexPath.item]

        let emoji = displayEmoji(for: item)
        cell.configure(emoji: emoji, fontSize: emojiSize)
        cell.toneRevision = toneRevision
        cell.isAccessibilityElement = true
        cell.accessibilityLabel = emoji
        cell.accessibilityTraits = .button
        cell.accessibilityHint = (enableSkinTones && item.toneEnabled)
            ? EmojiLabels.accessibility("skinToneHint", strings: accessibilityStrings)
            : nil

        // Add long press for tone-enabled emojis
        if enableSkinTones && item.toneEnabled {
            cell.enableLongPress { [weak self, weak cell] in
                guard let self, let cell, let path = self.collectionView.indexPath(for: cell) else { return }
                self.showSkinTonePicker(for: item, at: path)
            }
        } else {
            cell.disableLongPress()
        }
    }

    func collectionView(
        _ collectionView: UICollectionView,
        viewForSupplementaryElementOfKind kind: String,
        at indexPath: IndexPath
    ) -> UICollectionReusableView {
        let header = collectionView.dequeueReusableSupplementaryView(
            ofKind: kind,
            withReuseIdentifier: "SectionHeader",
            for: indexPath
        ) as! SectionHeaderView
        let title = sections[indexPath.section].title
        let displayName = categoryNames[title] ?? EmojiLabels.category(title, names: [:])
        header.configure(title: displayName, theme: currentTheme, textAlignment: headerTextAlignment)
        header.isAccessibilityElement = true
        header.accessibilityLabel = EmojiLabels.category(title, names: categoryNames)
        header.accessibilityTraits = .header
        return header
    }

    // MARK: - UICollectionViewDelegate

    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        // Prefetched cells may have missed refreshVisibleCells while offscreen.
        guard let cell = cell as? EmojiCell,
              sections.indices.contains(indexPath.section),
              sections[indexPath.section].data.indices.contains(indexPath.item) else { return }
        let item = sections[indexPath.section].data[indexPath.item]
        if cell.needsUpdate(fontSize: emojiSize, longPressEnabled: enableSkinTones && item.toneEnabled)
            || (item.toneEnabled && EmojiToneRefresh.isStale(cellRevision: cell.toneRevision, bulkRevision: bulkToneRevision)) {
            configure(cell, at: indexPath)
        }
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        dismissSkinTonePicker()
        if enableHaptics {
            selectionFeedback.selectionChanged()
        }
        if enableAnimations, let cell = collectionView.cellForItem(at: indexPath) as? EmojiCell {
            cell.animateSelection()
        }
        let item = sections[indexPath.section].data[indexPath.item]
        delegate?.gridView(self, didSelectEmoji: displayEmoji(for: item), item: item, toneChanged: false)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if SkinTonePopoverRules.dismissesOnScroll(
            voiceOverRunning: UIAccessibility.isVoiceOverRunning,
            userScrolling: scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating
        ) {
            dismissSkinTonePicker()
        }

        if scrollView.isDragging, let sheetGestureDelegate {
            handleSheetDrag(scrollView, delegate: sheetGestureDelegate)
        }
        syncActiveSection()
    }

    func syncActiveSection() {
        guard !isScrollingProgrammatically, !sections.isEmpty, !collectionView.bounds.isEmpty else { return }

        // Use a point just below the top of the visible area to determine the current section
        let probeY = collectionView.contentOffset.y + 80
        let probePoint = CGPoint(x: collectionView.bounds.midX, y: probeY)

        if let indexPath = collectionView.indexPathForItem(at: probePoint) {
            delegate?.gridView(self, didScrollToSectionAt: indexPath.section)
        } else {
            for section in (0..<sections.count).reversed() {
                let headerIndexPath = IndexPath(item: 0, section: section)
                if let attrs = collectionView.layoutAttributesForSupplementaryElement(
                    ofKind: UICollectionView.elementKindSectionHeader,
                    at: headerIndexPath
                ), attrs.frame.origin.y <= collectionView.contentOffset.y + 60 {
                    delegate?.gridView(self, didScrollToSectionAt: section)
                    return
                }
            }
        }
    }

    private func handleSheetDrag(_ scrollView: UIScrollView, delegate: EmojiSheetGestureDelegate) {
        let top = -scrollView.adjustedContentInset.top
        guard let gesture = sheetDrag.update(
            translationY: scrollView.panGestureRecognizer.translation(in: scrollView).y,
            atTop: scrollView.contentOffset.y <= top + 1,
            canPull: delegate.canPullSheet
        ) else { return }
        delegate.handleGridGesture(gesture)
        if case .pull = gesture, scrollView.contentOffset.y != top {
            scrollView.contentOffset.y = top
        }
    }

    // The scroll delegate's end-drag callback doesn't distinguish a cancelled pan.
    @objc private func handlePullEnd(_ pan: UIPanGestureRecognizer) {
        guard pan.state == .ended || pan.state == .cancelled || pan.state == .failed else { return }
        if let gesture = sheetDrag.end(
            translationY: pan.translation(in: collectionView).y,
            velocityY: pan.velocity(in: collectionView).y,
            cancelled: pan.state != .ended
        ) {
            sheetGestureDelegate?.handleGridGesture(gesture)
        }
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        isScrollingProgrammatically = false
        syncActiveSection()
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        isScrollingProgrammatically = false
        sheetDrag = EmojiGridDrag()
    }

    // MARK: - Skin Tone Picker

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { dismissSkinTonePicker() }
    }

    private func showSkinTonePicker(for item: EmojiItem, at indexPath: IndexPath) {
        guard enableSkinTones, item.toneEnabled, window != nil else { return }
        dismissSkinTonePicker()

        guard let cell = collectionView.cellForItem(at: indexPath) else { return }
        let targetView = superview ?? self
        let cellFrameInTarget = collectionView.convert(cell.frame, to: targetView)

        if enableHaptics {
            impactFeedbackMedium.impactOccurred()
        }

        let picker = EmojiSkinTonePicker(item: item, theme: currentTheme, accessibilityStrings: accessibilityStrings)
        picker.enableHaptics = enableHaptics
        picker.onAccessibilityEscape = { [weak self, weak picker] in
            guard let self, let picker, self.skinTonePicker === picker else { return }
            let anchor = self.collectionView.cellForItem(at: indexPath)
            self.dismissSkinTonePicker()
            UIAccessibility.post(notification: .layoutChanged, argument: anchor)
        }
        picker.onEmojiSelected = { [weak self, weak picker] emoji, modifier in
            guard let self, let picker, self.skinTonePicker === picker, self.enableSkinTones,
                  self.sections.indices.contains(indexPath.section),
                  self.sections[indexPath.section].data.indices.contains(indexPath.item),
                  self.sections[indexPath.section].data[indexPath.item].id == item.id else { return }
            let changed = EmojiSkinTonePreferences.shared.save(modifier, for: item.id)
            self.dismissSkinTonePicker()
            self.delegate?.gridView(self, didSelectEmoji: emoji, item: item, toneChanged: changed)
        }

        targetView.addSubview(picker)
        picker.translatesAutoresizingMaskIntoConstraints = false

        let pickerWidth = min(EmojiSkinTonePicker.contentWidth, max(0, targetView.bounds.width - 16))
        let pickerHeight: CGFloat = 56

        var centerX = cellFrameInTarget.midX
        let halfWidth = pickerWidth / 2
        centerX = max(halfWidth + 8, min(targetView.bounds.width - halfWidth - 8, centerX))

        NSLayoutConstraint.activate([
            picker.centerXAnchor.constraint(equalTo: targetView.leftAnchor, constant: centerX),
            picker.bottomAnchor.constraint(equalTo: targetView.topAnchor, constant: cellFrameInTarget.minY - 4),
            picker.widthAnchor.constraint(equalToConstant: pickerWidth),
            picker.heightAnchor.constraint(equalToConstant: pickerHeight),
        ])

        skinTonePicker = picker

        picker.alpha = 0
        picker.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseOut, animations: {
            picker.alpha = 1
            picker.transform = .identity
        }) { [weak self, weak picker] _ in
            guard let self, let picker, self.skinTonePicker === picker else { return }
            UIAccessibility.post(notification: .layoutChanged, argument: picker.selectedButton ?? picker)
        }
    }

    private func dismissSkinTonePicker() {
        guard let picker = skinTonePicker else { return }
        skinTonePicker = nil
        picker.onEmojiSelected = nil
        picker.onAccessibilityEscape = nil
        picker.isUserInteractionEnabled = false
        picker.accessibilityViewIsModal = false
        picker.accessibilityElementsHidden = true
        UIView.animate(withDuration: 0.15, animations: {
            picker.alpha = 0
            picker.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        }) { _ in
            picker.removeFromSuperview()
        }
    }
}

// MARK: - Emoji Cell

private class EmojiCell: UICollectionViewCell {
    private let emojiLabel = UILabel()
    var toneRevision = 0
    private var longPressAction: (() -> Void)?
    private var longPressGesture: UILongPressGestureRecognizer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        emojiLabel.translatesAutoresizingMaskIntoConstraints = false
        emojiLabel.font = .systemFont(ofSize: PickerInputs.emojiSize())
        emojiLabel.textAlignment = .center
        contentView.addSubview(emojiLabel)
        NSLayoutConstraint.activate([
            emojiLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            emojiLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(emoji: String, fontSize: CGFloat = PickerInputs.emojiSize()) {
        emojiLabel.text = emoji
        emojiLabel.font = .systemFont(ofSize: fontSize)
    }

    func needsUpdate(fontSize: CGFloat, longPressEnabled: Bool) -> Bool {
        emojiLabel.font.pointSize != fontSize || (longPressGesture != nil) != longPressEnabled
    }

    func animateSelection() {
        let pulse = CAKeyframeAnimation(keyPath: "transform.scale")
        pulse.values = [1, 0.85, 1]
        pulse.duration = 0.16
        emojiLabel.layer.add(pulse, forKey: "selection")
    }

    func enableLongPress(action: @escaping () -> Void) {
        longPressAction = action
        if longPressGesture == nil {
            let gesture = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
            gesture.minimumPressDuration = 0.5
            contentView.addGestureRecognizer(gesture)
            longPressGesture = gesture
        }
    }

    func disableLongPress() {
        longPressAction = nil
        if let gesture = longPressGesture {
            contentView.removeGestureRecognizer(gesture)
            longPressGesture = nil
        }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began {
            longPressAction?()
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        emojiLabel.layer.removeAnimation(forKey: "selection")
        emojiLabel.text = nil
        disableLongPress()
    }
}

// MARK: - Section Header

private class SectionHeaderView: UICollectionReusableView {
    static var spansFullWidth: Bool {
        if #available(iOS 16.0, *) {
            return true
        }
        return false
    }

    private let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 14, weight: .bold)
        titleLabel.textAlignment = .natural
        addSubview(titleLabel)
        let inset = EmojiGridMetrics.headerTitleInset(fullWidthHeader: Self.spansFullWidth)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, theme: EmojiSheetTheme, textAlignment: NSTextAlignment) {
        titleLabel.text = title
        titleLabel.textAlignment = textAlignment
        titleLabel.textColor = theme.textSecondaryColor
        backgroundColor = theme.backgroundColor
    }
}
