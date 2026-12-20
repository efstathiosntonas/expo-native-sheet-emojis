import UIKit

private struct EmojiDataSnapshot: Sendable {
    let sections: [EmojiSection]
    let keywords: [String: [String]]
    let itemsByID: [String: EmojiItem]

    init(sections: [EmojiSection], keywords: [String: [String]]) {
        self.sections = sections
        self.keywords = keywords
        self.itemsByID = Dictionary(
            sections.lazy.flatMap { $0.data }.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }
}

// MARK: - EmojiSheetUIView

class EmojiSheetUIView: UIView,
    EmojiSearchBarDelegate,
    EmojiCategoryStripDelegate,
    EmojiGridViewDelegate
{
    private enum LayoutConstants {
        static let searchBarTopSpacing: CGFloat = 24
        static let searchBarHorizontalInset: CGFloat = 12
        static let searchBarHeight: CGFloat = 40
        static let searchBarBottomSpacing: CGFloat = 8
        static let categoryStripHeight: CGFloat = 44
        static let floatingBarHorizontalInset: CGFloat = 16
        static let floatingBarBottomInset: CGFloat = 8
        static let floatingBarCornerRadius: CGFloat = 22
        static let keyboardBottomSpacing: CGFloat = 16
    }

    static let defaultNoResultsText = "No emojis found"
    var onEmojiSelected: (([String: Any]) -> Void)?
    var canSelectEmoji: (() -> Bool)?
    var searchPlaceholder: String? {
        didSet { if let v = searchPlaceholder { searchBar.setPlaceholder(v) } }
    }
    var noResultsText: String? {
        didSet { if let v = noResultsText { emptyStateLabel.text = v } }
    }
    var onSearchFocusChanged: ((Bool) -> Void)?
    var sheetGestureDelegate: EmojiSheetGestureDelegate? {
        get { gridView.sheetGestureDelegate }
        set { gridView.sheetGestureDelegate = newValue }
    }

    // MARK: - Configurable Properties

    var columns = PickerInputs.columns() {
        didSet {
            columns = PickerInputs.columns(columns)
            gridView.columns = columns
        }
    }
    var emojiSize = PickerInputs.emojiSize() {
        didSet {
            emojiSize = PickerInputs.emojiSize(emojiSize)
            gridView.emojiSize = emojiSize
        }
    }
    var showSearch: Bool = true {
        didSet {
            guard showSearch != oldValue else { return }
            if !showSearch {
                searchBar.reset()
                if currentSearchText != nil { rebuildSections(searchText: nil) }
            }
            configureLayout()
        }
    }
    var showRecents: Bool = true {
        didSet { if showRecents != oldValue { rebuildLoadedSections() } }
    }
    var enableSkinTones: Bool = true {
        didSet { gridView.enableSkinTones = enableSkinTones }
    }
    var enableHaptics: Bool = true {
        didSet { gridView.enableHaptics = enableHaptics }
    }
    var enableAnimations: Bool = false {
        didSet { gridView.enableAnimations = enableAnimations }
    }
    var recentLimit = PickerInputs.recentLimit() {
        didSet {
            recentLimit = PickerInputs.recentLimit(recentLimit)
            if recentLimit != oldValue { rebuildLoadedSections() }
        }
    }
    var categoryBarPosition: String = "top" {
        didSet { if categoryBarPosition != oldValue { configureLayout() } }
    }
    var layoutDirection: String = "auto" {
        didSet { applyLayoutDirection() }
    }
    var categoryNames: [String: String]? {
        didSet { if categoryNames != oldValue { rebuildLoadedSections() } }
    }
    var excludeEmojis: Set<String> = [] {
        didSet {
            // The legacy keycap ID excluded both # and *.
            if excludeEmojis.contains("keycap") { excludeEmojis.insert("keycap_asterisk") }
            if excludeEmojis != oldValue { rebuildLoadedSections() }
        }
    }

    var onThemeChanged: ((EmojiSheetTheme) -> Void)?
    private var systemStyle: UIUserInterfaceStyle?
    private var currentTheme: EmojiSheetTheme = .light
    private var allSections: [EmojiSection] = []
    private var itemsByID: [String: EmojiItem] = [:]
    // Values are normalized once at load time so search scoring only compares strings.
    private var localizedKeywords: [String: [String]] = [:]
    private var currentSearchText: String?
    private var loadTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    // Search work is cancellable. The generation counter remains as a lightweight
    // secondary guard so stale results never apply after a newer query wins.
    private var searchGeneration: Int = 0
    private var baseGridBottomInset: CGFloat = 0
    private var keyboardGridBottomInset: CGFloat = 0
    private var keyboardFrameInScreen: CGRect?
    private var keyboardTracking: CADisplayLink?

    private let searchBar = EmojiSearchBar()
    private let categoryStrip = EmojiCategoryStrip()
    private let gridView = EmojiGridView()
    private let emptyStateLabel = UILabel()

    // Bottom bar mode views
    private var bottomBarBlurView: UIVisualEffectView?
    private var placementConstraints: [NSLayoutConstraint] = []

    private static let mountedPickers = NSHashTable<EmojiSheetUIView>.weakObjects()
    private let isModal: Bool

    // MARK: - Init

    init(frame: CGRect = .zero, isModal: Bool = false) {
        self.isModal = isModal
        super.init(frame: frame)
        setupViews()
        if #available(iOS 17.0, *) {
            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: EmojiSheetUIView, _: UITraitCollection) in
                view.refreshSystemTheme()
            }
        }
        if !isModal { registerKeyboardNotifications() }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        loadTask?.cancel()
        searchTask?.cancel()
        NotificationCenter.default.removeObserver(self)
        keyboardTracking?.invalidate()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            Self.mountedPickers.remove(self)
            stopTrackingKeyboard()
        } else {
            updateEmbeddedKeyboardInset()
            startTrackingKeyboardIfNeeded()
            refreshSystemTheme()
            Self.mountedPickers.add(self)
            if !allSections.isEmpty {
                refreshRecents()
                gridView.refreshSkinTones()
            }
        }
    }

    // MARK: - Setup

    private func setupViews() {
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        categoryStrip.translatesAutoresizingMaskIntoConstraints = false
        gridView.translatesAutoresizingMaskIntoConstraints = false

        emptyStateLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyStateLabel.text = Self.defaultNoResultsText
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.font = .systemFont(ofSize: 16)
        emptyStateLabel.isHidden = true

        addSubview(searchBar)
        addSubview(gridView)
        addSubview(emptyStateLabel)
        addSubview(categoryStrip)

        searchBar.delegate = self
        categoryStrip.delegate = self
        gridView.delegate = self

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: topAnchor, constant: LayoutConstants.searchBarTopSpacing),
            searchBar.leadingAnchor.constraint(equalTo: leadingAnchor, constant: LayoutConstants.searchBarHorizontalInset),
            searchBar.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -LayoutConstants.searchBarHorizontalInset),
            searchBar.heightAnchor.constraint(equalToConstant: LayoutConstants.searchBarHeight),
            gridView.leadingAnchor.constraint(equalTo: leadingAnchor),
            gridView.trailingAnchor.constraint(equalTo: trailingAnchor),
            gridView.bottomAnchor.constraint(equalTo: bottomAnchor),
            emptyStateLabel.topAnchor.constraint(equalTo: gridView.topAnchor, constant: 40),
            emptyStateLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            emptyStateLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            categoryStrip.heightAnchor.constraint(equalToConstant: LayoutConstants.categoryStripHeight),
        ])
        configureLayout()
        applyLayoutDirection()
    }

    private func applyLayoutDirection() {
        let attribute: UISemanticContentAttribute
        switch layoutDirection {
        case "rtl":
            attribute = .forceRightToLeft
        case "ltr":
            attribute = .forceLeftToRight
        default:
            attribute = .unspecified
        }

        semanticContentAttribute = attribute
        searchBar.applyLayoutDirection(attribute)
        categoryStrip.applyLayoutDirection(attribute)
        gridView.applyLayoutDirection(attribute)
    }

    private func configureLayout() {
        NSLayoutConstraint.deactivate(placementConstraints)

        // Remove old bottom bar blur + shadow wrapper if present
        bottomBarBlurView?.superview?.removeFromSuperview()
        bottomBarBlurView = nil

        // Search bar visibility
        searchBar.isHidden = !showSearch

        let contentTop = showSearch ? searchBar.bottomAnchor : topAnchor
        let spacing = showSearch ? LayoutConstants.searchBarBottomSpacing : LayoutConstants.searchBarTopSpacing
        if categoryBarPosition == "bottom" {
            // Bottom bar mode: floating pill with blur at bottom
            // Shadow wrapper (can't put shadow on clipsToBounds view)
            let shadowWrapper = UIView()
            shadowWrapper.translatesAutoresizingMaskIntoConstraints = false
            shadowWrapper.backgroundColor = .clear
            shadowWrapper.layer.shadowColor = UIColor.black.cgColor
            shadowWrapper.layer.shadowOpacity = 0.12
            shadowWrapper.layer.shadowRadius = 8
            shadowWrapper.layer.shadowOffset = CGSize(width: 0, height: 2)
            addSubview(shadowWrapper)

            let blurView = UIVisualEffectView(effect: bottomBarBlurEffect)
            blurView.translatesAutoresizingMaskIntoConstraints = false
            blurView.clipsToBounds = true
            blurView.layer.cornerRadius = LayoutConstants.floatingBarCornerRadius
            shadowWrapper.addSubview(blurView)
            bottomBarBlurView = blurView

            // Pin blur to shadow wrapper
            NSLayoutConstraint.activate([
                blurView.topAnchor.constraint(equalTo: shadowWrapper.topAnchor),
                blurView.leadingAnchor.constraint(equalTo: shadowWrapper.leadingAnchor),
                blurView.trailingAnchor.constraint(equalTo: shadowWrapper.trailingAnchor),
                blurView.bottomAnchor.constraint(equalTo: shadowWrapper.bottomAnchor),
            ])

            categoryStrip.removeFromSuperview()
            blurView.contentView.addSubview(categoryStrip)
            categoryStrip.translatesAutoresizingMaskIntoConstraints = false
            categoryStrip.isFloating = true

            // Floating pill: inset from edges, above safe area
            let pillBottom = shadowWrapper.bottomAnchor.constraint(
                equalTo: safeAreaLayoutGuide.bottomAnchor,
                constant: -LayoutConstants.floatingBarBottomInset)
            let pillLeading = shadowWrapper.leadingAnchor.constraint(
                equalTo: leadingAnchor,
                constant: LayoutConstants.floatingBarHorizontalInset)
            let pillTrailing = shadowWrapper.trailingAnchor.constraint(
                equalTo: trailingAnchor,
                constant: -LayoutConstants.floatingBarHorizontalInset)
            let pillHeight = shadowWrapper.heightAnchor.constraint(
                equalToConstant: LayoutConstants.categoryStripHeight)

            placementConstraints = [
                gridView.topAnchor.constraint(equalTo: contentTop, constant: spacing),
                pillBottom, pillLeading, pillTrailing, pillHeight,
                categoryStrip.leadingAnchor.constraint(equalTo: blurView.contentView.leadingAnchor),
                categoryStrip.trailingAnchor.constraint(equalTo: blurView.contentView.trailingAnchor),
                categoryStrip.topAnchor.constraint(equalTo: blurView.contentView.topAnchor),
            ]

            // Bottom content inset so grid content scrolls above the floating bar
            baseGridBottomInset = LayoutConstants.categoryStripHeight
                + LayoutConstants.floatingBarBottomInset * 2
        } else {
            // Top bar mode (default)
            // Make sure categoryStrip is in self (not in blur)
            if categoryStrip.superview !== self {
                categoryStrip.removeFromSuperview()
                addSubview(categoryStrip)
                categoryStrip.translatesAutoresizingMaskIntoConstraints = false
            }
            categoryStrip.isFloating = false

            baseGridBottomInset = 0
            placementConstraints = [
                categoryStrip.topAnchor.constraint(equalTo: contentTop, constant: spacing),
                categoryStrip.leadingAnchor.constraint(equalTo: leadingAnchor),
                categoryStrip.trailingAnchor.constraint(equalTo: trailingAnchor),
                gridView.topAnchor.constraint(equalTo: categoryStrip.bottomAnchor),
            ]
        }

        NSLayoutConstraint.activate(placementConstraints)
        applyGridBottomInset()
    }

    // The modal controller already sizes the picker to end at the keyboard.
    func setSheetKeyboardDocked(_ docked: Bool) {
        keyboardGridBottomInset = docked ? LayoutConstants.keyboardBottomSpacing : 0
        applyGridBottomInset()
    }

    private func registerKeyboardNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillChangeFrame(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillHide(_:)),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    @objc private func keyboardWillChangeFrame(_ notification: Notification) {
        guard let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            return
        }
        keyboardFrameInScreen = keyboardFrame
        updateEmbeddedKeyboardInset(animatedWith: notification)
        startTrackingKeyboardIfNeeded()
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        keyboardFrameInScreen = nil
        stopTrackingKeyboard()
        keyboardGridBottomInset = 0
        applyGridBottomInset(animatedWith: notification)
    }

    fileprivate func updateEmbeddedKeyboardInset(animatedWith notification: Notification? = nil) {
        guard let keyboardFrame = keyboardFrameInScreen, let screen = window?.windowScene?.screen else { return }
        let inset = EmojiKeyboardInset.gridBottomInset(
            keyboardFrame: gridView.convert(keyboardFrame, from: screen.coordinateSpace),
            gridBounds: gridView.bounds,
            systemBottomInset: gridView.systemBottomInset,
            spacing: LayoutConstants.keyboardBottomSpacing
        )
        guard notification != nil || inset != keyboardGridBottomInset else { return }
        keyboardGridBottomInset = inset
        applyGridBottomInset(animatedWith: notification)
    }

    private func startTrackingKeyboardIfNeeded() {
        guard keyboardTracking == nil, keyboardFrameInScreen != nil, window != nil else { return }
        let target = KeyboardTrackingTarget(view: self)
        let link = CADisplayLink(target: target, selector: #selector(KeyboardTrackingTarget.tick))
        link.add(to: .main, forMode: .common)
        keyboardTracking = link
    }

    private func stopTrackingKeyboard() {
        keyboardTracking?.invalidate()
        keyboardTracking = nil
    }

    private func applyGridBottomInset(animatedWith notification: Notification? = nil) {
        let barInset = bottomBarBlurView?.superview?.isHidden == true ? 0 : baseGridBottomInset
        let inset = barInset + keyboardGridBottomInset
        guard
            let notification,
            let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval,
            let curve = notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? Int
        else {
            gridView.setBottomContentInset(inset)
            return
        }

        let options = UIView.AnimationOptions(rawValue: UInt(curve << 16)).union(.beginFromCurrentState)
        UIView.animate(withDuration: duration, delay: 0, options: options) {
            self.gridView.setBottomContentInset(inset)
            self.layoutIfNeeded()
        }
    }

    // MARK: - Data Loading (cached across instances)

    // Warmup and all pickers share a task. Cancelling one picker stops
    // its UI update without cancelling the catalog read.
    private static var cachedSnapshot: EmojiDataSnapshot?
    private static var catalogTask: Task<EmojiDataSnapshot, Never>?
    static var hasCachedData: Bool { cachedSnapshot != nil }

    static func warmCache() {
        Task { _ = await loadCatalog() }
    }

    private static func loadCatalog() async -> EmojiDataSnapshot {
        if let cachedSnapshot { return cachedSnapshot }
        if let catalogTask { return await catalogTask.value }

        let task = Task<EmojiDataSnapshot, Never> {
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .utility).async {
                    continuation.resume(returning: EmojiDataSnapshot(
                        sections: parseEmojiJSON(),
                        keywords: loadAllKeywords()
                    ))
                }
            }
        }
        catalogTask = task
        let snapshot = await task.value
        cachedSnapshot = snapshot
        catalogTask = nil
        return snapshot
    }

    nonisolated private static func loadAllKeywords() -> [String: [String]] {
        let bundle = Bundle(for: EmojiSheetUIView.self)
        var merged: [String: [String]] = [:]

        // Translation files are copied into ios/translations/ by the config plugin.
        // The podspec bundles translations/*.json into the module's resource bundle.
        // CocoaPods may copy them flat (root level) or preserve the subdirectory.
        // We check both locations.

        // 1. Check translations/ subdirectory
        if let translationsURL = bundle.url(forResource: "translations", withExtension: nil) {
            if let urls = try? FileManager.default.contentsOfDirectory(at: translationsURL, includingPropertiesForKeys: nil)
                .filter({ $0.pathExtension == "json" }) {
                for url in urls {
                    Self.mergeKeywords(from: url, into: &merged)
                }
            }
        }

        // 2. Fallback: check flat bundle root for known locale files
        if merged.isEmpty {
            let locales = ["ca", "cs", "de", "el", "en", "es", "fi", "fr", "hi", "hu",
                           "it", "ja", "ko", "nl", "pl", "pt", "ru", "sv", "tr", "uk", "zh"]
            for locale in locales {
                if let url = bundle.url(forResource: locale, withExtension: "json") {
                    Self.mergeKeywords(from: url, into: &merged)
                }
            }
        }

        return merged.mapValues { Array(Set($0)) }
    }

    nonisolated private static func mergeKeywords(from url: URL, into merged: inout [String: [String]]) {
        guard let data = try? Data(contentsOf: url),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: [String]]
        else { return }
        for (key, value) in dict {
            let normalized = normalizedSearchKeywords(value)
            guard !normalized.isEmpty else { continue }

            if var existing = merged[key] {
                existing.append(contentsOf: normalized)
                merged[key] = existing
            } else {
                merged[key] = normalized
            }
        }
    }

    func loadDataAsync() {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            let snapshot = await Self.loadCatalog()
            guard let self, !Task.isCancelled else { return }
            self.allSections = snapshot.sections
            self.itemsByID = snapshot.itemsByID
            self.localizedKeywords = snapshot.keywords
            self.rebuildSections(searchText: self.currentSearchText)
        }
    }

    private func rebuildLoadedSections() {
        guard !allSections.isEmpty else { return }
        rebuildSections(searchText: currentSearchText)
    }

    nonisolated private static func parseEmojiJSON() -> [EmojiSection] {
        let bundle = Bundle(for: EmojiSheetUIView.self)
        guard let url = bundle.url(forResource: "emojis", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
        else {
            return []
        }

        let maxVersion = ProcessInfo.processInfo.operatingSystemVersion.maxSupportedEmojiVersion
        return json.compactMap { sectionDict -> EmojiSection? in
            guard let title = sectionDict["title"] as? String,
                  let items = sectionDict["data"] as? [[String: Any]]
            else {
                return nil
            }
            let emojis = items.compactMap { item -> EmojiItem? in
                guard let emoji = item["emoji"] as? String,
                      let name = item["name"] as? String,
                      let v = item["v"] as? String,
                      let keywords = item["keywords"] as? [String],
                      let id = item["id"] as? String
                else {
                    return nil
                }
                let emojiVersion = Double(v) ?? 0
                guard emojiVersion <= maxVersion else { return nil }
                let normalizedName = normalizeSearchText(name)
                let toneVersion = item["toneVersion"] as? Double ?? emojiVersion
                return EmojiItem(
                    emoji: emoji,
                    name: name,
                    toneTemplate: toneVersion <= maxVersion ? item["toneTemplate"] as? String : nil,
                    id: id,
                    normalizedName: normalizedName,
                    transliteratedName: transliteration(of: name, normalized: normalizedName),
                    normalizedKeywords: normalizedSearchKeywords(keywords)
                )
            }
            return EmojiSection(title: title, data: emojis)
        }
    }

    private var filteredAllSections: [EmojiSection] {
        guard !excludeEmojis.isEmpty else { return allSections }
        return allSections.map { section in
            EmojiSection(title: section.title, data: section.data.filter { !excludeEmojis.contains($0.id) })
        }.filter { !$0.data.isEmpty }
    }

    private var mergedCategoryNames: [String: String] {
        var names = EmojiLabels.defaultCategoryNames
        if let custom = categoryNames {
            for (key, value) in custom {
                names[key] = value
            }
        }
        return names
    }

    private func rebuildSections(searchText: String?) {
        let wasSearching = currentSearchText != nil
        currentSearchText = searchText
        searchTask?.cancel()

        guard let search = searchText, !search.isEmpty else {
            searchGeneration += 1
            emptyStateLabel.isHidden = true
            gridView.isHidden = false
            var sections: [EmojiSection] = []
            if showRecents {
                let freq = recentItems()
                if !freq.isEmpty {
                    sections.append(EmojiSection(title: "frequently_used", data: freq))
                }
            }
            sections.append(contentsOf: filteredAllSections)
            let names = mergedCategoryNames
            categoryStrip.updateCategories(sections.map { $0.title }, names: names)
            gridView.updateSections(sections, categoryNames: names)
            if wasSearching { gridView.scrollToTop() }
            gridView.syncActiveSection()
            return
        }

        categoryStrip.beginSearch(names: mergedCategoryNames)
        emptyStateLabel.isHidden = true
        gridView.isHidden = false
        gridView.updateSections([], categoryNames: mergedCategoryNames)
        gridView.scrollToTop()

        searchGeneration += 1
        let generation = searchGeneration
        let sections = filteredAllSections
        let keywords = localizedKeywords

        searchTask = Task.detached(priority: .userInitiated) { [weak self, sections, keywords, search, generation] in
            let normalized = Self.normalizeSearchText(search)
            let searchVariants = [normalized, Self.transliteration(of: search, normalized: normalized)]
                .compactMap { $0 }.filter { !$0.isEmpty }
            var scored: [(item: EmojiItem, score: Int)] = []

            for section in sections {
                if Task.isCancelled { return }
                for item in section.data {
                    if Task.isCancelled { return }
                    let score = Self.relevanceScore(
                        item: item,
                        searchVariants: searchVariants,
                        localizedKeywords: keywords
                    )
                    if score > 0 {
                        scored.append((item, score))
                    }
                }
            }

            guard !Task.isCancelled else { return }
            scored.sort { $0.score > $1.score }
            let matchedItems = scored.map { $0.item }
            guard !Task.isCancelled else { return }
            await self?.displaySearchResults(matchedItems, generation: generation)
        }
    }

    private func displaySearchResults(_ items: [EmojiItem], generation: Int) {
        guard !Task.isCancelled, generation == searchGeneration else { return }
        let sections = items.isEmpty ? [] : [EmojiSection(title: "search_results", data: items)]
        emptyStateLabel.isHidden = !items.isEmpty
        gridView.isHidden = items.isEmpty
        gridView.updateSections(sections, categoryNames: mergedCategoryNames)
        gridView.scrollToTop()
    }

    nonisolated private static func localizedKeywordsForEmoji(_ emoji: String, in dict: [String: [String]]) -> [String] {
        if let kw = dict[emoji] { return kw }
        let stripped = String(emoji.unicodeScalars.filter { $0.value != 0xFE0E && $0.value != 0xFE0F })
        if stripped != emoji, let kw = dict[stripped] { return kw }
        return []
    }

    // Relevance scoring for search results:
    // 100 = exact name match, 90 = name starts with, 80 = exact keyword,
    // 70 = keyword starts with, 50 = name contains, 30 = keyword contains,
    // 10 = localized keyword contains. Returns 0 for no match.
    nonisolated private static func relevanceScore(
        item: EmojiItem,
        searchVariants: [String],
        localizedKeywords: [String: [String]]
    ) -> Int {
        // Check name
        for variant in searchVariants {
            if item.normalizedName == variant { return 100 }
            if item.normalizedName.hasPrefix(variant) { return 90 }
        }

        // Check built-in keywords
        var bestScore = 0
        for kwNorm in item.normalizedKeywords {
            for variant in searchVariants {
                if kwNorm == variant { bestScore = max(bestScore, 80) }
                else if kwNorm.hasPrefix(variant) { bestScore = max(bestScore, 70) }
                else if kwNorm.contains(variant) { bestScore = max(bestScore, 30) }
            }
            if bestScore >= 80 { break }
        }

        // Check name contains (lower priority than keyword exact/startsWith)
        if bestScore < 50 {
            for variant in searchVariants {
                if item.normalizedName.contains(variant) { bestScore = max(bestScore, 50) }
            }
        }

        if bestScore > 0 { return bestScore }

        // Check localized keywords
        let localKw = Self.localizedKeywordsForEmoji(item.emoji, in: localizedKeywords)
        for kwNorm in localKw {
            if searchVariants.contains(where: { kwNorm.contains($0) }) { return 10 }
        }

        // Transliteration fallback for non-Latin scripts
        if let name = item.transliteratedName, searchVariants.contains(where: { name.contains($0) }) { return 5 }

        return 0
    }

    // MARK: - Preferences

    static func clearRecents() {
        UserDefaults.standard.removeObject(forKey: EmojiRecents.key)
        for picker in mountedPickers.allObjects { picker.refreshRecents([]) }
    }

    static func clearSkinTonePreferences(completion: @escaping () -> Void) {
        let tones = EmojiSkinTonePreferences.shared
        let generation = tones.beginClear()
        DispatchQueue.global(qos: .userInitiated).async {
            let keys = EmojiSkinTonePreferences.keys(in: .standard)
            DispatchQueue.main.async {
                if tones.finishClear(generation, keys: keys) {
                    for picker in mountedPickers.allObjects { picker.gridView.refreshSkinTones() }
                }
                completion()
            }
        }
    }

    private func recentItems(_ orderedIDs: [String]? = nil) -> [EmojiItem] {
        let ids = orderedIDs ?? EmojiRecents(records: UserDefaults.standard.dictionary(forKey: EmojiRecents.key)).orderedIDs()
        return EmojiRecents.items(from: ids, in: itemsByID, excluding: excludeEmojis, limit: recentLimit)
    }

    private var canShowRecents: Bool {
        showRecents && currentSearchText == nil && !allSections.isEmpty
    }

    private func refreshRecents(_ orderedIDs: [String]? = nil) {
        guard canShowRecents else { return }
        if let keys = gridView.updateRecents(recentItems(orderedIDs)) {
            categoryStrip.updateCategories(keys)
        }
        gridView.syncActiveSection()
    }

    nonisolated private static func normalizeSearchText(_ text: String) -> String {
        text
            .precomposedStringWithCompatibilityMapping
            .folding(
                options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
                locale: .current
            )
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: .current)
    }

    nonisolated private static func transliteration(of text: String, normalized: String) -> String? {
        guard let latin = text.applyingTransform(.toLatin, reverse: false), latin != text else { return nil }
        let variant = normalizeSearchText(latin)
        return variant.isEmpty || variant == normalized ? nil : variant
    }

    nonisolated private static func normalizedSearchKeywords(_ keywords: [String]) -> [String] {
        Array(
            Set(
                keywords
                    .map(normalizeSearchText)
                    .filter { !$0.isEmpty }
            )
        )
    }

    // MARK: - Theme

    private var bottomBarBlurEffect: UIBlurEffect {
        let isLight = currentTheme.backgroundColor.perceivedBrightness > 0.5
        return UIBlurEffect(style: isLight ? .systemThinMaterialLight : .systemThinMaterialDark)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if #available(iOS 17.0, *) { return }
        refreshSystemTheme()
    }

    private func refreshSystemTheme() {
        guard let systemStyle, systemStyle != traitCollection.userInterfaceStyle else { return }
        updateTheme("system")
    }

    func updateTheme(_ theme: String) {
        let style = traitCollection.userInterfaceStyle
        systemStyle = theme == "system" ? style : nil
        currentTheme = .named(theme, interfaceStyle: style)
        applyCurrentTheme()
    }

    func applyCustomTheme(_ theme: EmojiSheetTheme) {
        systemStyle = nil
        currentTheme = theme
        applyCurrentTheme()
    }

    private func applyCurrentTheme() {
        backgroundColor = currentTheme.backgroundColor
        searchBar.applyTheme(currentTheme)
        categoryStrip.applyTheme(currentTheme)
        bottomBarBlurView?.effect = bottomBarBlurEffect
        gridView.applyTheme(currentTheme)
        emptyStateLabel.textColor = currentTheme.textSecondaryColor
        onThemeChanged?(currentTheme)
    }

    // MARK: - EmojiSearchBarDelegate

    func searchBar(_ searchBar: EmojiSearchBar, didChangeText text: String) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        rebuildSections(searchText: trimmedText.isEmpty ? nil : trimmedText)
    }

    func searchBarDidBeginEditing(_ searchBar: EmojiSearchBar) {
        onSearchFocusChanged?(true)
        if categoryBarPosition == "bottom" {
            bottomBarBlurView?.superview?.isHidden = true
            applyGridBottomInset()
        }
    }

    func searchBarDidEndEditing(_ searchBar: EmojiSearchBar) {
        onSearchFocusChanged?(false)
        if categoryBarPosition == "bottom" {
            bottomBarBlurView?.superview?.isHidden = false
            applyGridBottomInset()
        }
    }

    // MARK: - EmojiCategoryStripDelegate

    func categoryStrip(_ strip: EmojiCategoryStrip, didSelectCategoryAt index: Int) {
        gridView.scrollToSection(index)
    }

    // MARK: - EmojiGridViewDelegate

    func gridView(_ gridView: EmojiGridView, didSelectEmoji emoji: String, item: EmojiItem, toneChanged: Bool) {
        guard canSelectEmoji?() ?? true else { return }
        var recents = EmojiRecents(records: UserDefaults.standard.dictionary(forKey: EmojiRecents.key))
        recents.record(item.id)
        let pickers = Self.mountedPickers.allObjects + [self]
        recents.prune(keeping: EmojiRecents.retainedCount(for: pickers.map { (limit: $0.recentLimit, excluded: $0.excludeEmojis.count) }))
        UserDefaults.standard.set(recents.records, forKey: EmojiRecents.key)
        let data: [String: Any] = [
            "emoji": emoji,
            "name": item.name,
            "id": item.id,
        ]
        onEmojiSelected?(data)
        lazy var orderedIDs = recents.orderedIDs()
        for picker in Self.mountedPickers.allObjects {
            if picker === self && isModal { continue }
            if picker.canShowRecents { picker.refreshRecents(orderedIDs) }
            if toneChanged { picker.gridView.refreshSkinTones(for: item.id) }
        }
    }

    func gridView(_ gridView: EmojiGridView, didScrollToSectionAt index: Int) {
        categoryStrip.selectCategory(at: index)
    }
}

@MainActor
private final class KeyboardTrackingTarget: NSObject {
    weak var view: EmojiSheetUIView?

    init(view: EmojiSheetUIView) {
        self.view = view
    }

    @objc func tick() {
        view?.updateEmbeddedKeyboardInset()
    }
}
