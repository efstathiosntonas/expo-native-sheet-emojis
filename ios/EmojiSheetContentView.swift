import ExpoModulesCore
import UIKit

// MARK: - Data Models

struct EmojiItem: Sendable {
    let emoji: String
    let name: String
    let toneTemplate: String?
    let id: String
    let normalizedName: String
    let normalizedKeywords: [String]

    static let skinToneModifiers = ["\u{1F3FB}", "\u{1F3FC}", "\u{1F3FD}", "\u{1F3FE}", "\u{1F3FF}"]
    var toneEnabled: Bool { toneTemplate != nil }

    func applyingSkinTone(_ modifier: String) -> String {
        guard let toneTemplate, Self.skinToneModifiers.contains(modifier) else { return emoji }
        // The catalog stores the fully qualified light variant, including both modifiers for couples.
        return toneTemplate.replacingOccurrences(of: Self.skinToneModifiers[0], with: modifier, options: .literal)
    }
}

struct EmojiSection: Sendable {
    let title: String
    var data: [EmojiItem]
}

// MARK: - Content View (ExpoView wrapper)

class EmojiSheetContentView: ExpoView {
    let onEmojiSelected = EventDispatcher()
    let onDismiss = EventDispatcher()
    let onOpen = EventDispatcher()
    private let pickerView = EmojiSheetUIView()
    private var attachmentId: String?
    private var attachmentGeneration = 0
    private var themeName = "light"
    private var customTheme: [String: Any]?

    required init(appContext: AppContext? = nil) {
        super.init(appContext: appContext)
        pickerView.translatesAutoresizingMaskIntoConstraints = false
        pickerView.onEmojiSelected = { [weak self] data in
            self?.onEmojiSelected(data)
        }
        addSubview(pickerView)
        NSLayoutConstraint.activate([
            pickerView.topAnchor.constraint(equalTo: topAnchor),
            pickerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            pickerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            pickerView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        pickerView.loadDataAsync()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        attachmentGeneration &+= 1
        if window != nil {
            if attachmentId == nil {
                let id = UUID().uuidString
                attachmentId = id
                onOpen(["attachmentId": id])
            }
        } else if let attachmentId {
            // A transient detach (reparenting, brief clipping) reattaches on the next
            // runloop. Defer the dismiss and skip it if the view came back, so onDismiss
            // fires only when the view stays detached (e.g. real unmount).
            let generation = attachmentGeneration
            // Keep the view for this one turn so the module can report a detach
            // even after Fabric removes the view's event target.
            DispatchQueue.main.async { [self] in
                guard attachmentGeneration == generation, window == nil else { return }
                self.attachmentId = nil
                let event = ["attachmentId": attachmentId]
                let module = appContext?.moduleRegistry.get(moduleWithName: "EmojiSheet") as? EmojiSheetModule
                module?.sendEvent("onEmojiSheetViewDismissed", event)
                onDismiss(event)
            }
        }
    }

    func updateTheme(_ theme: String) {
        themeName = theme
        applyTheme()
    }

    func updateCustomTheme(_ values: [String: Any]?) {
        customTheme = values
        applyTheme()
    }

    private func applyTheme() {
        if themeName == "custom" {
            pickerView.applyCustomTheme(.custom(customTheme ?? [:]))
        } else {
            pickerView.updateTheme(themeName)
        }
    }

    func updateCategoryBarPosition(_ position: String) {
        pickerView.categoryBarPosition = position
    }

    func updateLayoutDirection(_ direction: String) {
        pickerView.layoutDirection = direction
    }

    func updateColumns(_ columns: Int) {
        pickerView.columns = columns
    }

    func updateEmojiSize(_ size: CGFloat) {
        pickerView.emojiSize = size
    }

    func updateRecentLimit(_ limit: Int) {
        pickerView.recentLimit = limit
    }

    func updateShowSearch(_ show: Bool) {
        pickerView.showSearch = show
    }

    func updateShowRecents(_ show: Bool) {
        pickerView.showRecents = show
    }

    func updateEnableSkinTones(_ enable: Bool) {
        pickerView.enableSkinTones = enable
    }

    func updateEnableHaptics(_ enable: Bool) {
        pickerView.enableHaptics = enable
    }

    func updateEnableAnimations(_ enable: Bool) {
        pickerView.enableAnimations = enable
    }

    func updateSearchPlaceholder(_ text: String) {
        pickerView.searchPlaceholder = text
    }

    func updateNoResultsText(_ text: String) {
        pickerView.noResultsText = text
    }

    func updateCategoryNames(_ names: [String: String]) {
        pickerView.categoryNames = names
    }

    func updateAccessibilityStrings(_ strings: [String: String]) {
        pickerView.accessibilityStrings = strings
    }

    func updateExcludeEmojis(_ ids: [String]) {
        pickerView.excludeEmojis = Set(ids)
    }

    func applyPendingChanges() {
        pickerView.applyPendingChanges()
    }
}
