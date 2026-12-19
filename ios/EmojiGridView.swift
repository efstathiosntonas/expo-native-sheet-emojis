import UIKit

protocol EmojiGridViewDelegate: AnyObject {
    func gridView(_ gridView: EmojiGridView, didSelectEmoji emoji: String, item: EmojiItem)
    func gridView(_ gridView: EmojiGridView, didScrollToSectionAt index: Int)
}

class EmojiGridView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    enum SheetGesture {
        case expand
        case pull(CGFloat)
        case release(distance: CGFloat, velocity: CGFloat)
        case cancel
    }

    weak var delegate: EmojiGridViewDelegate?
    var onSheetGesture: ((SheetGesture) -> Void)?

    var columns: Int = 7 {
        didSet { if columns != oldValue { rebuildLayout() } }
    }
    var emojiSize: CGFloat = 32 {
        didSet { if emojiSize != oldValue { refreshVisibleCells() } }
    }
    var cellHeight: CGFloat = 48 {
        didSet { if cellHeight != oldValue { rebuildLayout() } }
    }
    var enableSkinTones: Bool = true {
        didSet {
            guard enableSkinTones != oldValue else { return }
            if !enableSkinTones { dismissSkinTonePicker() }
            refreshVisibleCells()
        }
    }
    var enableHaptics: Bool = true
    var enableAnimations: Bool = false

    private lazy var selectionFeedback = UISelectionFeedbackGenerator()
    private lazy var impactFeedbackMedium = UIImpactFeedbackGenerator(style: .medium)

    private var sections: [EmojiSection] = []
    private var categoryNames: [String: String] = [:]
    private var currentTheme: EmojiSheetTheme = .light
    private var headerTextAlignment: NSTextAlignment = .left
    private var collectionView: UICollectionView!
    private var skinTonePicker: EmojiSkinTonePicker?
    private var isScrollingProgrammatically = false
    private var lastContentOffsetY: CGFloat = 0
    private var didRequestSheetExpansionDuringDrag = false
    private let topPullActivationThreshold: CGFloat = 32
    private var topPullStartTranslationY: CGFloat?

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
        let height = cellHeight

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
        section.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 12, trailing: 8)

        let headerSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1.0),
            heightDimension: .absolute(32)
        )
        let header = NSCollectionLayoutBoundarySupplementaryItem(
            layoutSize: headerSize,
            elementKind: UICollectionView.elementKindSectionHeader,
            alignment: .top
        )
        header.pinToVisibleBounds = true
        section.boundarySupplementaryItems = [header]

        return UICollectionViewCompositionalLayout { _, _ in section }
    }

    private func rebuildLayout() {
        collectionView.setCollectionViewLayout(createLayout(), animated: false)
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
        self.sections = newSections
        self.categoryNames = categoryNames
        UIView.performWithoutAnimation {
            collectionView.collectionViewLayout.invalidateLayout()
            collectionView.reloadData()
            collectionView.layoutIfNeeded()
        }
    }

    func applyTheme(_ theme: EmojiSheetTheme) {
        currentTheme = theme
        collectionView.indicatorStyle = indicatorStyle(for: theme)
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
        let indexPath = IndexPath(item: 0, section: index)
        // The header pins to the visible bounds, so its queried origin.y can be the
        // sticky position rather than the section's natural top. Items never pin, so
        // derive the section top from the first item and the (stable) header height.
        if let itemAttributes = collectionView.layoutAttributesForItem(at: indexPath) {
            let headerHeight = collectionView.layoutAttributesForSupplementaryElement(
                ofKind: UICollectionView.elementKindSectionHeader,
                at: indexPath
            )?.frame.height ?? 32
            let sectionTopInset: CGFloat = 4
            let sectionTop = itemAttributes.frame.origin.y - headerHeight - sectionTopInset
            let minOffset = -collectionView.adjustedContentInset.top
            let maxOffset = max(
                minOffset,
                collectionView.contentSize.height - collectionView.bounds.height + collectionView.adjustedContentInset.bottom
            )
            let target = min(max(sectionTop - collectionView.adjustedContentInset.top, minOffset), maxOffset)
            let shouldAnimate = abs(collectionView.contentOffset.y - target) > 0.5
            isScrollingProgrammatically = shouldAnimate
            collectionView.setContentOffset(CGPoint(x: 0, y: target), animated: shouldAnimate)
        }
    }

    func scrollToTop() {
        isScrollingProgrammatically = false
        let topOffset = CGPoint(x: 0, y: -collectionView.adjustedContentInset.top)
        collectionView.setContentOffset(topOffset, animated: false)
    }

    func setBottomContentInset(_ inset: CGFloat) {
        collectionView.contentInset.bottom = inset
        collectionView.verticalScrollIndicatorInsets.bottom = inset
    }

    // MARK: - Skin Tone Helpers

    static func applyingSkinTone(_ modifier: String, to emoji: String) -> String {
        var scalars = Array(emoji.unicodeScalars)
        if scalars.count >= 1, let modifierScalar = modifier.unicodeScalars.first {
            scalars.insert(modifierScalar, at: 1)
        }
        return String(String.UnicodeScalarView(scalars))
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

        // Check for persisted skin tone
        var displayEmoji = item.emoji
        if item.toneEnabled {
            if let savedTone = UserDefaults.standard.string(forKey: "EmojiSkinTone_\(item.id)") {
                displayEmoji = Self.applyingSkinTone(savedTone, to: item.emoji)
            }
        }

        cell.configure(emoji: displayEmoji, fontSize: emojiSize)
        cell.isAccessibilityElement = true
        cell.accessibilityLabel = item.name
        cell.accessibilityTraits = .button
        cell.accessibilityHint = (enableSkinTones && item.toneEnabled) ? "Hold to select skin tone" : nil

        // Add long press for tone-enabled emojis
        if enableSkinTones && item.toneEnabled {
            cell.enableLongPress { [weak self] in
                self?.showSkinTonePicker(for: item, at: indexPath)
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
        let displayName = categoryNames[title] ?? title.replacingOccurrences(of: "_", with: " ").capitalized
        header.configure(title: displayName, theme: currentTheme, textAlignment: headerTextAlignment)
        header.isAccessibilityElement = true
        header.accessibilityLabel = EmojiLabels.category(title, names: categoryNames)
        return header
    }

    // MARK: - UICollectionViewDelegate

    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt indexPath: IndexPath) {
        // Prefetched cells may have missed refreshVisibleCells while offscreen.
        guard let cell = cell as? EmojiCell,
              sections.indices.contains(indexPath.section),
              sections[indexPath.section].data.indices.contains(indexPath.item) else { return }
        let item = sections[indexPath.section].data[indexPath.item]
        if cell.needsUpdate(fontSize: emojiSize, longPressEnabled: enableSkinTones && item.toneEnabled) {
            configure(cell, at: indexPath)
        }
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if enableHaptics {
            selectionFeedback.selectionChanged()
        }
        if enableAnimations, let cell = collectionView.cellForItem(at: indexPath) as? EmojiCell {
            cell.animateSelection()
        }
        let item = sections[indexPath.section].data[indexPath.item]
        var emoji = item.emoji
        if item.toneEnabled, let savedTone = UserDefaults.standard.string(forKey: "EmojiSkinTone_\(item.id)") {
            emoji = Self.applyingSkinTone(savedTone, to: item.emoji)
        }
        delegate?.gridView(self, didSelectEmoji: emoji, item: item)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        dismissSkinTonePicker()

        if scrollView.isDragging, let onSheetGesture {
            handleSheetDrag(scrollView, send: onSheetGesture)
        }
        guard !isScrollingProgrammatically else { return }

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

    private func handleSheetDrag(_ scrollView: UIScrollView, send: (SheetGesture) -> Void) {
        let currentOffsetY = scrollView.contentOffset.y
        let deltaY = currentOffsetY - lastContentOffsetY
        lastContentOffsetY = currentOffsetY
        let top = -scrollView.adjustedContentInset.top
        let translation = scrollView.panGestureRecognizer.translation(in: scrollView).y
        if topPullStartTranslationY == nil, currentOffsetY <= top + 1, translation > topPullActivationThreshold {
            topPullStartTranslationY = translation
        }
        if let start = topPullStartTranslationY {
            if currentOffsetY != top { scrollView.contentOffset.y = top }
            send(.pull(max(0, translation - start)))
        } else if deltaY > 2, !didRequestSheetExpansionDuringDrag {
            didRequestSheetExpansionDuringDrag = true
            send(.expand)
        }
    }

    // The scroll delegate's end-drag callback doesn't distinguish a cancelled pan.
    @objc private func handlePullEnd(_ pan: UIPanGestureRecognizer) {
        guard let start = topPullStartTranslationY else { return }
        switch pan.state {
        case .ended:
            topPullStartTranslationY = nil
            let distance = max(0, pan.translation(in: collectionView).y - start)
            onSheetGesture?(.release(distance: distance, velocity: pan.velocity(in: collectionView).y))
        case .cancelled, .failed:
            topPullStartTranslationY = nil
            onSheetGesture?(.cancel)
        default:
            break
        }
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        isScrollingProgrammatically = false
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        isScrollingProgrammatically = false
        lastContentOffsetY = scrollView.contentOffset.y
        didRequestSheetExpansionDuringDrag = false
        topPullStartTranslationY = nil
    }

    // MARK: - Skin Tone Picker

    private func showSkinTonePicker(for item: EmojiItem, at indexPath: IndexPath) {
        guard enableSkinTones, item.toneEnabled else { return }
        dismissSkinTonePicker()

        guard let cell = collectionView.cellForItem(at: indexPath) else { return }
        let targetView = superview ?? self
        let cellFrameInTarget = collectionView.convert(cell.frame, to: targetView)

        if enableHaptics {
            impactFeedbackMedium.impactOccurred()
        }

        let picker = EmojiSkinTonePicker(
            baseEmoji: item.emoji,
            emojiId: item.id,
            theme: currentTheme
        )
        picker.enableHaptics = enableHaptics
        picker.onEmojiSelected = { [weak self, weak picker] emoji, modifier in
            guard let self, let picker, self.skinTonePicker === picker, self.enableSkinTones,
                  self.sections.indices.contains(indexPath.section),
                  self.sections[indexPath.section].data.indices.contains(indexPath.item),
                  self.sections[indexPath.section].data[indexPath.item].id == item.id else { return }
            if let modifier = modifier {
                UserDefaults.standard.set(modifier, forKey: "EmojiSkinTone_\(item.id)")
            } else {
                UserDefaults.standard.removeObject(forKey: "EmojiSkinTone_\(item.id)")
            }
            self.collectionView.reloadItems(at: [indexPath])
            self.delegate?.gridView(self, didSelectEmoji: emoji, item: item)
            self.dismissSkinTonePicker()
        }

        targetView.addSubview(picker)
        picker.translatesAutoresizingMaskIntoConstraints = false

        let pickerWidth: CGFloat = 6 * 48 + 16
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
        UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseOut) {
            picker.alpha = 1
            picker.transform = .identity
        }
    }

    private func dismissSkinTonePicker() {
        guard let picker = skinTonePicker else { return }
        skinTonePicker = nil
        picker.onEmojiSelected = nil
        picker.isUserInteractionEnabled = false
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
    private var longPressAction: (() -> Void)?
    private var longPressGesture: UILongPressGestureRecognizer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        emojiLabel.translatesAutoresizingMaskIntoConstraints = false
        emojiLabel.font = .systemFont(ofSize: 32)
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

    func configure(emoji: String, fontSize: CGFloat = 32) {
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
    private let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 14, weight: .bold)
        titleLabel.textAlignment = .natural
        addSubview(titleLabel)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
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
