import UIKit

private final class ToneScrollView: UIScrollView {
    override func touchesShouldCancel(in view: UIView) -> Bool {
        // A drag can start on any choice, including the buttons at either edge.
        if view is UIButton { return true }
        return super.touchesShouldCancel(in: view)
    }
}

class EmojiSkinTonePicker: UIView {
    static let contentWidth: CGFloat = 6 * 48 + 16
    var onEmojiSelected: ((_ emoji: String, _ modifier: String?) -> Void)?
    var enableHaptics: Bool = PickerInputs.enableHaptics()
    var onAccessibilityEscape: (() -> Void)?

    private let item: EmojiItem
    private let accessibilityStrings: [String: String]
    private var buttons: [UIButton] = []
    private var selectedIndex = 0

    var selectedButton: UIButton? {
        buttons.indices.contains(selectedIndex) ? buttons[selectedIndex] : nil
    }

    init(item: EmojiItem, theme: EmojiSheetTheme, accessibilityStrings: [String: String] = [:]) {
        self.item = item
        self.accessibilityStrings = accessibilityStrings
        super.init(frame: .zero)
        accessibilityViewIsModal = true
        setupViews(theme: theme)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews(theme: EmojiSheetTheme) {
        backgroundColor = theme.searchBarBackgroundColor
        layer.cornerRadius = 16
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 12
        layer.shadowOffset = CGSize(width: 0, height: 4)

        let stackView = UIStackView()
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.distribution = .fillEqually
        stackView.alignment = .center
        stackView.spacing = 2
        let scroll = ToneScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.delaysContentTouches = false
        addSubview(scroll)
        scroll.addSubview(stackView)
        let content = scroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            stackView.widthAnchor.constraint(equalToConstant: Self.contentWidth - 16),
            stackView.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor, constant: -8),
            stackView.topAnchor.constraint(equalTo: content.topAnchor, constant: 4),
            stackView.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 8),
            stackView.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -8),
            stackView.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -4),
        ])

        // Base emoji (no modifier)
        let baseButton = createButton(emoji: item.emoji, tag: 0)
        stackView.addArrangedSubview(baseButton)
        buttons.append(baseButton)

        // Skin tone variants
        for (index, modifier) in EmojiItem.skinToneModifiers.enumerated() {
            let toned = item.applyingSkinTone(modifier)
            let button = createButton(emoji: toned, tag: index + 1)
            stackView.addArrangedSubview(button)
            buttons.append(button)
        }

        selectedIndex = SkinTonePopoverRules.selectedIndex(
            savedTone: EmojiSkinTonePreferences.shared.tone(for: item.id),
            modifiers: EmojiItem.skinToneModifiers
        )
        highlightButton(at: selectedIndex, theme: theme)
    }

    private func createButton(emoji: String, tag: Int) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(emoji, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 28)
        button.tag = tag
        button.addTarget(self, action: #selector(buttonTapped(_:)), for: .touchUpInside)
        button.layer.cornerRadius = 10
        button.accessibilityLabel = EmojiLabels.accessibility(EmojiLabels.skinToneKeys[tag], strings: accessibilityStrings)
        return button
    }

    private func highlightButton(at index: Int, theme: EmojiSheetTheme) {
        guard index < buttons.count else { return }
        buttons[index].backgroundColor = theme.accentColor.withAlphaComponent(0.25)
        buttons[index].accessibilityTraits.insert(.selected)
    }

    override func accessibilityPerformEscape() -> Bool {
        guard let onAccessibilityEscape else { return false }
        onAccessibilityEscape()
        return true
    }

    @objc private func buttonTapped(_ sender: UIButton) {
        if enableHaptics {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        let tag = sender.tag
        if tag == 0 {
            // Base emoji, no modifier
            onEmojiSelected?(item.emoji, nil)
        } else {
            let modifier = EmojiItem.skinToneModifiers[tag - 1]
            let toned = item.applyingSkinTone(modifier)
            onEmojiSelected?(toned, modifier)
        }
    }
}
