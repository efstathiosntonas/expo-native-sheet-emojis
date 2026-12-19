import ExpoModulesCore
import UIKit

public class EmojiSheetModule: Module {
    private final class Presentation {
        let window: UIWindow
        let controller: SheetViewController
        let promise: Promise
        weak var previousKeyWindow: UIWindow?
        weak var owner: EmojiSheetModule?
        let ownerID: ObjectIdentifier
        var dismissPromises: [Promise] = []
        var result: [String: Any]?
        var sceneObserver: NSObjectProtocol?

        init(
            owner: EmojiSheetModule,
            window: UIWindow,
            controller: SheetViewController,
            promise: Promise,
            previousKeyWindow: UIWindow?
        ) {
            self.owner = owner
            self.ownerID = ObjectIdentifier(owner)
            self.window = window
            self.controller = controller
            self.promise = promise
            self.previousKeyWindow = previousKeyWindow
        }

        var isAttached: Bool {
            guard let scene = window.windowScene else { return false }
            return scene.activationState != .unattached
        }

        func hideWindow() {
            let wasKey = window.isKeyWindow
            window.isHidden = true
            window.rootViewController = nil
            if wasKey, let scene = window.windowScene, scene.activationState == .foregroundActive,
               let previous = previousKeyWindow, previous.windowScene === scene, !previous.isHidden {
                previous.makeKey()
            }
        }

        func stopObservingScene() {
            if let sceneObserver {
                NotificationCenter.default.removeObserver(sceneObserver)
            }
            sceneObserver = nil
        }
    }

    private static let openPresentations = NSHashTable<Presentation>.weakObjects()
    private var currentPresentation: Presentation?

    public func definition() -> ModuleDefinition {
        Name("EmojiSheet")

        Events("onSheetOpened", "onEmojiSheetViewDismissed")

        OnCreate {
            EmojiSheetUIView.warmCache()
            let moduleID = ObjectIdentifier(self)
            DispatchQueue.main.async {
                KeyboardFrameTracker.shared.start()
                EmojiSheetModule.tearDownPresentations(stale: moduleID, callerIsDestroyed: false)
            }
        }

        OnDestroy {
            let moduleID = ObjectIdentifier(self)
            if Thread.isMainThread {
                EmojiSheetModule.tearDownPresentations(stale: moduleID, callerIsDestroyed: true)
            } else {
                DispatchQueue.main.async {
                    EmojiSheetModule.tearDownPresentations(stale: moduleID, callerIsDestroyed: true)
                }
            }
        }

        AsyncFunction("present") { (options: [String: Any], promise: Promise) in
            self.presentSheet(options: options, promise: promise)
        }
        .runOnQueue(DispatchQueue.main)

        AsyncFunction("dismiss") { (promise: Promise) in
            guard let presentation = self.currentPresentation else {
                promise.resolve()
                return
            }
            presentation.dismissPromises.append(promise)
            self.dismissSheet(presentation)
        }
        .runOnQueue(DispatchQueue.main)

        AsyncFunction("clearRecents") {
            EmojiSheetUIView.clearRecents()
        }
        .runOnQueue(DispatchQueue.main)

        AsyncFunction("clearSkinTonePreferences") { (promise: Promise) in
            EmojiSheetUIView.clearSkinTonePreferences { promise.resolve() }
        }
        .runOnQueue(DispatchQueue.main)

        View(EmojiSheetContentView.self) {
            Prop("theme") { (view, theme: String?) in
                view.updateTheme(theme ?? "light")
            }
            Prop("categoryBarPosition") { (view, position: String?) in
                view.updateCategoryBarPosition(position ?? "top")
            }
            Prop("layoutDirection") { (view, direction: String?) in
                view.updateLayoutDirection(direction ?? "auto")
            }
            Prop("columns") { (view, columns: Int?) in
                view.updateColumns(columns ?? PickerInputs.columns())
            }
            Prop("emojiSize") { (view, size: Double?) in
                view.updateEmojiSize(size ?? PickerInputs.emojiSize())
            }
            Prop("recentLimit") { (view, limit: Int?) in
                view.updateRecentLimit(limit ?? PickerInputs.recentLimit())
            }
            Prop("showSearch") { (view, show: Bool?) in
                view.updateShowSearch(show ?? true)
            }
            Prop("showRecents") { (view, show: Bool?) in
                view.updateShowRecents(show ?? true)
            }
            Prop("enableSkinTones") { (view, enable: Bool?) in
                view.updateEnableSkinTones(enable ?? true)
            }
            Prop("enableHaptics") { (view, enable: Bool?) in
                view.updateEnableHaptics(enable ?? true)
            }
            Prop("enableAnimations") { (view, enable: Bool?) in
                view.updateEnableAnimations(enable ?? false)
            }
            Prop("searchPlaceholder") { (view, text: String?) in
                view.updateSearchPlaceholder(text ?? EmojiSearchBar.defaultPlaceholder)
            }
            Prop("noResultsText") { (view, text: String?) in
                view.updateNoResultsText(text ?? EmojiSheetUIView.defaultNoResultsText)
            }
            Prop("categoryNames") { (view, names: [String: String]?) in
                view.updateCategoryNames(names ?? [:])
            }
            Prop("excludeEmojis") { (view, ids: [String]?) in
                view.updateExcludeEmojis(ids ?? [])
            }
            Events("onEmojiSelected", "onDismiss", "onOpen")
        }
    }

    // MARK: - Presentation via dedicated UIWindow

    private func presentSheet(options: [String: Any], promise: Promise) {
        let previous = currentPresentation
        var inheritedKeyWindow: UIWindow?
        switch EmojiSheetPresentationGate.decide(
            hasCurrent: previous != nil,
            isClosing: previous?.result != nil,
            isAttached: previous?.isAttached ?? false
        ) {
        case .reject:
            promise.resolve(["cancelled": true])
            return
        case .replace:
            if let previous {
                inheritedKeyWindow = previous.previousKeyWindow
                if !previous.isAttached { previous.hideWindow() }
                finish(previous)
            }
        case .present:
            break
        }

        guard let presenter = appContext?.utilities?.currentViewController(),
              let windowScene = presenter.viewIfLoaded?.window?.windowScene,
              windowScene.activationState == .foregroundActive
        else {
            promise.resolve(["cancelled": true])
            return
        }

        let themeString = options["theme"] as? String ?? "light"

        // Parse new options
        let snapPoints = (options["snapPoints"] as? [Double]) ?? [0.5, 1.0]
        let columns = (options["columns"] as? Int) ?? PickerInputs.columns()
        let emojiSize: CGFloat = options["emojiSize"] as? Double ?? PickerInputs.emojiSize()
        let showSearch = (options["showSearch"] as? Bool) ?? true
        let showRecents = (options["showRecents"] as? Bool) ?? true
        let enableSkinTones = (options["enableSkinTones"] as? Bool) ?? true
        let enableHaptics = (options["enableHaptics"] as? Bool) ?? true
        let enableAnimations = (options["enableAnimations"] as? Bool) ?? false
        let recentLimit = (options["recentLimit"] as? Int) ?? PickerInputs.recentLimit()
        let gestureEnabled = (options["gestureEnabled"] as? Bool) ?? true
        let backdropOpacity = (options["backdropOpacity"] as? Double).map { CGFloat($0) }
        let categoryBarPosition = (options["categoryBarPosition"] as? String) ?? "top"
        let layoutDirection = (options["layoutDirection"] as? String) ?? "auto"
        let categoryNames = options["categoryNames"] as? [String: String]
        let excludeEmojis = Set((options["excludeEmojis"] as? [String]) ?? [])

        // Create a dedicated window above the main app window
        let window = UIWindow(windowScene: windowScene)
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear

        // Build the emoji picker
        let pickerView = EmojiSheetUIView(isModal: true)
        if let sp = options["searchPlaceholder"] as? String { pickerView.searchPlaceholder = sp }
        if let nr = options["noResultsText"] as? String { pickerView.noResultsText = nr }
        pickerView.columns = columns
        pickerView.emojiSize = emojiSize
        pickerView.showSearch = showSearch
        pickerView.showRecents = showRecents
        pickerView.enableSkinTones = enableSkinTones
        pickerView.enableHaptics = enableHaptics
        pickerView.enableAnimations = enableAnimations
        pickerView.recentLimit = recentLimit
        pickerView.categoryBarPosition = categoryBarPosition
        pickerView.layoutDirection = layoutDirection
        pickerView.categoryNames = categoryNames
        pickerView.excludeEmojis = excludeEmojis

        let sheetVC = SheetViewController(backdropOpacity: backdropOpacity)
        pickerView.onThemeChanged = { [weak sheetVC] theme in
            sheetVC?.applyTheme(theme)
        }
        if themeString == "custom" {
            pickerView.applyCustomTheme(customTheme(options))
        } else {
            pickerView.updateTheme(themeString)
        }
        let mediumRatio = min(max(CGFloat(snapPoints.first ?? 0.5), 0.05), 1)
        let largeRatio = min(max(CGFloat(snapPoints.dropFirst().first ?? 1.0), mediumRatio), 1)
        sheetVC.mediumDetentRatio = mediumRatio
        sheetVC.largeDetentRatio = largeRatio
        sheetVC.gestureEnabled = gestureEnabled
        sheetVC.embedPickerView(pickerView)
        let presentation = Presentation(
            owner: self,
            window: window,
            controller: sheetVC,
            promise: promise,
            previousKeyWindow: inheritedKeyWindow ?? windowScene.keyWindow
        )
        currentPresentation = presentation
        Self.openPresentations.add(presentation)
        let presentationId = options["presentationId"] as? String
        presentation.sceneObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didDisconnectNotification,
            object: windowScene,
            queue: .main
        ) { [weak self, weak presentation] _ in
            guard let presentation else { return }
            presentation.hideWindow()
            self?.finish(presentation)
        }

        pickerView.canSelectEmoji = { [weak self, weak presentation] in
            guard let self, let presentation else { return false }
            return self.currentPresentation === presentation && presentation.result == nil
        }
        pickerView.onEmojiSelected = { [weak self, weak presentation] data in
            guard let presentation else { return }
            self?.dismissSheet(presentation, result: data)
        }
        sheetVC.onAppear = { [weak self, weak presentation] in
            guard let self, let presentation, self.currentPresentation === presentation else { return }
            self.sendEvent("onSheetOpened", presentationId.map { ["presentationId": $0] } ?? [:])
        }
        sheetVC.onRequestDismiss = { [weak self, weak presentation] in
            guard let presentation else { return }
            self?.dismissSheet(presentation)
        }

        window.rootViewController = sheetVC
        window.makeKeyAndVisible()

        // If data is cached, load before the entry animation (no flash).
        // Otherwise load right after the controller is visible.
        if EmojiSheetUIView.hasCachedData {
            pickerView.loadDataAsync()
        } else {
            DispatchQueue.main.async { [weak self, weak presentation] in
                guard let presentation, self?.currentPresentation === presentation else { return }
                pickerView.loadDataAsync()
            }
        }
    }

    private func dismissSheet(_ presentation: Presentation, result: [String: Any] = ["cancelled": true]) {
        guard currentPresentation === presentation, presentation.result == nil else { return }
        presentation.result = result
        presentation.controller.dismissSheet { [weak self] in
            presentation.hideWindow()
            self?.finish(presentation)
        }
    }

    private func finish(_ presentation: Presentation) {
        guard currentPresentation === presentation else { return }
        currentPresentation = nil
        Self.openPresentations.remove(presentation)
        presentation.stopObservingScene()
        presentation.promise.resolve(presentation.result ?? ["cancelled": true])
        for promise in presentation.dismissPromises {
            promise.resolve()
        }
    }

    private static func tearDownPresentations(stale moduleID: ObjectIdentifier, callerIsDestroyed: Bool) {
        for presentation in openPresentations.allObjects where EmojiSheetPresentationGate.isStale(
            ownerAlive: presentation.owner != nil,
            ownedByCaller: presentation.ownerID == moduleID,
            callerIsDestroyed: callerIsDestroyed
        ) {
            openPresentations.remove(presentation)
            if let owner = presentation.owner, owner.currentPresentation === presentation {
                owner.currentPresentation = nil
            }
            presentation.stopObservingScene()
            presentation.hideWindow()
        }
    }

    private func customTheme(_ options: [String: Any]) -> EmojiSheetTheme {
        func color(_ key: String) -> UIColor? { parseColor(options[key] as? String) }

        let defaults = EmojiSheetTheme.light
        let secondary = color("textSecondaryColor") ?? defaults.textSecondaryColor
        return EmojiSheetTheme(
            backgroundColor: color("backgroundColor") ?? defaults.backgroundColor,
            searchBarBackgroundColor: color("searchBarBackgroundColor") ?? defaults.searchBarBackgroundColor,
            textColor: color("textColor") ?? defaults.textColor,
            textSecondaryColor: secondary,
            dividerColor: color("dividerColor") ?? defaults.dividerColor,
            accentColor: color("accentColor") ?? defaults.accentColor,
            categoryIconColor: color("categoryIconColor") ?? secondary,
            categoryActiveIconColor: color("categoryActiveIconColor"),
            categoryActiveBackgroundColor: color("categoryActiveBackgroundColor"),
            handleColor: color("handleColor"),
            categoryBarBackgroundColor: color("categoryBarBackgroundColor"),
            searchTextColor: color("searchTextColor"),
            placeholderTextColor: color("placeholderTextColor"),
            selectionColor: color("selectionColor")
        )
    }

    private func parseColor(_ hex: String?) -> UIColor? {
        guard let hex = hex, hex.hasPrefix("#"), hex.count >= 7 else { return nil }
        let start = hex.index(hex.startIndex, offsetBy: 1)
        let hexColor = String(hex[start...])
        guard let rgb = UInt64(hexColor, radix: 16) else { return nil }
        let hasAlpha = hexColor.count == 8
        if hasAlpha {
            return UIColor(
                red: CGFloat((rgb >> 24) & 0xFF) / 255,
                green: CGFloat((rgb >> 16) & 0xFF) / 255,
                blue: CGFloat((rgb >> 8) & 0xFF) / 255,
                alpha: CGFloat(rgb & 0xFF) / 255
            )
        }
        return UIColor(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}

// MARK: - Sheet VC

private final class SheetViewController: UIViewController, UIGestureRecognizerDelegate, EmojiSheetGestureDelegate {
    private enum Layout {
        static let backdropAlpha: CGFloat = 1
        static let sheetCornerRadius: CGFloat = 16
        static let sheetTopInset: CGFloat = 8
        static let grabberHeight: CGFloat = 5
        static let grabberTopInset: CGFloat = 8
        static let grabberWidth: CGFloat = 40
        static let fullHeightPanActivationZone: CGFloat = 40
    }

    private typealias Detent = EmojiSheetDetent

    private enum Drag {
        case handle(CGFloat)
        case grid(CGFloat)
    }

    var onAppear: (() -> Void)?
    var onRequestDismiss: (() -> Void)?
    var mediumDetentRatio: CGFloat = 0.5
    var largeDetentRatio: CGFloat = 1.0
    var gestureEnabled: Bool = true

    private let backdropView = UIView()
    private let sheetContainerView = UIView()
    private let grabberHitAreaView = UIControl()
    private let grabberView = UIView()
    private let contentContainerView = UIView()
    private let backdropOpacity: CGFloat?
    private var isAnimatingDismissal = false
    private var hasPresented = false
    private var hasPreparedInitialState = false
    private var currentDetent: Detent = .medium
    private var drag: Drag?
    private var panGestureRecognizer: UIPanGestureRecognizer?
    private var sheetTopConstraint: NSLayoutConstraint?
    private var sheetBottomConstraint: NSLayoutConstraint?
    private weak var pickerView: EmojiSheetUIView?
    private var keyboardObserver: NSObjectProtocol?
    private var keyboardOverlap: CGFloat = 0
    private var detentBeforeSearchFocus: Detent?

    init(backdropOpacity: CGFloat?) {
        self.backdropOpacity = backdropOpacity
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let keyboardObserver {
            NotificationCenter.default.removeObserver(keyboardObserver)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupViews()
        registerForKeyboardNotifications()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        guard !hasPresented, !isAnimatingDismissal else { return }
        hasPresented = true

        UIView.animate(
            withDuration: 0.28,
            delay: 0,
            usingSpringWithDamping: 0.96,
            initialSpringVelocity: 0.2,
            options: [.curveEaseOut]
        ) {
            self.backdropView.alpha = Layout.backdropAlpha
            self.applyDetentLayout()
            self.view.layoutIfNeeded()
        } completion: { [weak self] finished in
            // A keyboard animation can interrupt entry while the sheet stays visible.
            guard let self, !self.isAnimatingDismissal,
                  finished || self.viewIfLoaded?.window?.isHidden == false else { return }
            self.onAppear?()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        if !hasPresented, !hasPreparedInitialState {
            hasPreparedInitialState = true
            adoptVisibleKeyboard()
            backdropView.alpha = 0
            applyDetentLayout()
            sheetContainerView.transform = transformForDismissal()
            return
        }

        guard hasPresented, !isAnimatingDismissal else { return }
        applyDetentLayout()
    }

    override func accessibilityPerformEscape() -> Bool {
        requestDismiss()
        return true
    }

    func embedPickerView(_ embeddedView: EmojiSheetUIView) {
        pickerView = embeddedView
        embeddedView.translatesAutoresizingMaskIntoConstraints = false
        contentContainerView.addSubview(embeddedView)

        embeddedView.onSearchFocusChanged = { [weak self] focused in
            self?.setSearchFocused(focused)
        }
        embeddedView.sheetGestureDelegate = self

        NSLayoutConstraint.activate([
            embeddedView.topAnchor.constraint(equalTo: contentContainerView.topAnchor),
            embeddedView.leadingAnchor.constraint(equalTo: contentContainerView.leadingAnchor),
            embeddedView.trailingAnchor.constraint(equalTo: contentContainerView.trailingAnchor),
            embeddedView.bottomAnchor.constraint(equalTo: contentContainerView.bottomAnchor),
        ])
    }

    func dismissSheet(completion: @escaping () -> Void) {
        guard !isAnimatingDismissal else { return }
        isAnimatingDismissal = true

        UIView.animate(
            withDuration: 0.22,
            delay: 0,
            options: [.curveEaseIn]
        ) {
            self.backdropView.alpha = 0
            self.sheetContainerView.transform = self.transformForDismissal()
        } completion: { _ in
            completion()
        }
    }

    private func setDetent(_ detent: Detent, animated: Bool) {
        currentDetent = detent

        let updates = {
            self.applyDetentLayout()
            self.backdropView.alpha = Layout.backdropAlpha
            self.view.layoutIfNeeded()
        }

        if animated {
            UIView.animate(
                withDuration: 0.22,
                delay: 0,
                usingSpringWithDamping: 0.94,
                initialSpringVelocity: 0.15,
                options: [.curveEaseOut]
            ) {
                updates()
            }
        } else {
            updates()
        }
    }

    private func registerForKeyboardNotifications() {
        keyboardObserver = NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillChangeFrameNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleKeyboardNotification(notification)
        }
    }

    private func handleKeyboardNotification(_ notification: Notification) {
        guard !isAnimatingDismissal, let userInfo = notification.userInfo,
              let endFrameValue = userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue
        else {
            return
        }

        let endFrame = endFrameValue.cgRectValue
        let overlap = keyboardOverlap(for: endFrame)
        guard overlap != keyboardOverlap else { return }
        keyboardOverlap = overlap
        let duration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0.25
        let curveRaw = userInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? 7
        let animationOptions = UIView.AnimationOptions(rawValue: curveRaw << 16)
            .union(.beginFromCurrentState)

        UIView.animate(
            withDuration: duration,
            delay: 0,
            options: animationOptions
        ) {
            self.pickerView?.setSheetKeyboardDocked(overlap > 0)
            self.applyDetentLayout()
            self.view.layoutIfNeeded()
        }
    }

    private func adoptVisibleKeyboard() {
        guard let frame = KeyboardFrameTracker.shared.endFrame else { return }
        keyboardOverlap = keyboardOverlap(for: frame)
        pickerView?.setSheetKeyboardDocked(keyboardOverlap > 0)
    }

    private func keyboardOverlap(for endFrame: CGRect) -> CGFloat {
        guard let screen = view.window?.windowScene?.screen else { return 0 }
        let frame = view.convert(endFrame, from: screen.coordinateSpace)
        let bounds = view.bounds
        // A floating keyboard shouldn't move the entire sheet. The sheet's
        // bottom anchor is the window edge, so docking includes the safe area.
        guard frame.maxY >= bounds.maxY - 1, frame.minX <= bounds.minX + 1,
              frame.maxX >= bounds.maxX - 1 else { return 0 }
        let overlap = bounds.intersection(frame).height
        return overlap > view.safeAreaInsets.bottom ? overlap : 0
    }

    private func setSearchFocused(_ focused: Bool) {
        guard !isAnimatingDismissal else { return }
        if focused {
            if detentBeforeSearchFocus == nil {
                detentBeforeSearchFocus = currentDetent
            }
            setDetent(.large, animated: true)
        } else if let previousDetent = detentBeforeSearchFocus {
            detentBeforeSearchFocus = nil
            setDetent(keyboardOverlap > 0 ? .medium : previousDetent, animated: true)
        }
    }

    var canPullSheet: Bool {
        if case .handle = drag { return false }
        return !isAnimatingDismissal && currentDetent.acceptsGridPull(gestureEnabled: gestureEnabled)
    }

    func handleGridGesture(_ gesture: EmojiGridDrag.Gesture) {
        guard !isAnimatingDismissal else { return }
        if case .handle = drag { return }
        switch gesture {
        case .expand:
            guard currentDetent != .large else { return }
            setDetent(.large, animated: true)
        case .pull(let distance):
            if drag == nil {
                sheetContainerView.layer.removeAllAnimations()
                dismissKeyboardForSheetDrag()
            }
            let adjustedDistance = max(0, distance * 0.7)
            drag = .grid(adjustedDistance)
            applyDetentLayout()
            let progress = min(adjustedDistance / max(fullHeight, 1), 1)
            backdropView.alpha = Layout.backdropAlpha * (1 - progress * 0.5)
        case .release(let distance, let velocity):
            guard case .grid = drag else { return }
            drag = nil
            if EmojiGridPullRelease.dismisses(distance: distance, velocity: velocity, sheetHeight: fullHeight) {
                requestDismiss()
            } else {
                setDetent(currentDetent, animated: true)
            }
        case .cancel:
            guard case .grid = drag else { return }
            drag = nil
            setDetent(currentDetent, animated: true)
        }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === panGestureRecognizer,
              let panGesture = gestureRecognizer as? UIPanGestureRecognizer
        else {
            return true
        }

        let velocity = panGesture.velocity(in: sheetContainerView)
        guard abs(velocity.y) >= abs(velocity.x) else {
            return false
        }
        if !gestureEnabled {
            return currentDetent == .medium && velocity.y < 0
        }

        if currentDetent == .large {
            let location = panGesture.location(in: sheetContainerView)
            let activationHeight = Layout.grabberTopInset + Layout.grabberHeight + Layout.fullHeightPanActivationZone
            return location.y <= activationHeight
        }

        return true
    }

    func applyTheme(_ theme: EmojiSheetTheme) {
        backdropView.backgroundColor = UIColor.black.withAlphaComponent(backdropOpacity ?? theme.defaultBackdropOpacity)
        sheetContainerView.backgroundColor = theme.backgroundColor
        grabberView.backgroundColor = theme.handleColor
    }

    private func setupViews() {
        view.backgroundColor = .clear

        backdropView.translatesAutoresizingMaskIntoConstraints = false
        backdropView.alpha = 0

        if gestureEnabled {
            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleBackdropTap))
            backdropView.addGestureRecognizer(tapGesture)
        }

        sheetContainerView.translatesAutoresizingMaskIntoConstraints = false
        sheetContainerView.layer.cornerRadius = Layout.sheetCornerRadius
        sheetContainerView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetContainerView.layer.masksToBounds = true

        grabberHitAreaView.translatesAutoresizingMaskIntoConstraints = false
        grabberHitAreaView.backgroundColor = .clear
        grabberHitAreaView.isAccessibilityElement = true
        grabberHitAreaView.accessibilityLabel = "Dismiss emoji sheet"
        grabberHitAreaView.accessibilityHint = "Double-tap to dismiss."
        grabberHitAreaView.accessibilityTraits = .button
        grabberHitAreaView.addTarget(self, action: #selector(handleGrabberTap), for: .touchUpInside)

        grabberView.translatesAutoresizingMaskIntoConstraints = false
        grabberView.layer.cornerRadius = Layout.grabberHeight / 2
        grabberView.isUserInteractionEnabled = false

        contentContainerView.translatesAutoresizingMaskIntoConstraints = false
        contentContainerView.backgroundColor = .clear

        sheetContainerView.accessibilityViewIsModal = true
        view.addSubview(backdropView)
        view.addSubview(sheetContainerView)
        sheetContainerView.addSubview(contentContainerView)
        sheetContainerView.addSubview(grabberHitAreaView)
        grabberHitAreaView.addSubview(grabberView)

        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handleSheetPan(_:)))
        panGesture.delegate = self
        let panTarget = gestureEnabled ? sheetContainerView : grabberHitAreaView
        panTarget.addGestureRecognizer(panGesture)
        panGestureRecognizer = panGesture

        let sheetTopConstraint = sheetContainerView.topAnchor.constraint(
            equalTo: view.safeAreaLayoutGuide.topAnchor,
            constant: Layout.sheetTopInset
        )
        self.sheetTopConstraint = sheetTopConstraint
        let sheetBottomConstraint = sheetContainerView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        self.sheetBottomConstraint = sheetBottomConstraint

        NSLayoutConstraint.activate([
            backdropView.topAnchor.constraint(equalTo: view.topAnchor),
            backdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            sheetTopConstraint,
            sheetContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheetBottomConstraint,

            grabberHitAreaView.topAnchor.constraint(equalTo: sheetContainerView.topAnchor),
            grabberHitAreaView.centerXAnchor.constraint(equalTo: sheetContainerView.centerXAnchor),
            grabberHitAreaView.widthAnchor.constraint(equalToConstant: 96),
            grabberHitAreaView.heightAnchor.constraint(equalToConstant: 24),

            grabberView.topAnchor.constraint(
                equalTo: grabberHitAreaView.topAnchor,
                constant: Layout.grabberTopInset
            ),
            grabberView.centerXAnchor.constraint(equalTo: grabberHitAreaView.centerXAnchor),
            grabberView.widthAnchor.constraint(equalToConstant: Layout.grabberWidth),
            grabberView.heightAnchor.constraint(equalToConstant: Layout.grabberHeight),

            contentContainerView.topAnchor.constraint(equalTo: sheetContainerView.topAnchor),
            contentContainerView.leadingAnchor.constraint(equalTo: sheetContainerView.leadingAnchor),
            contentContainerView.trailingAnchor.constraint(equalTo: sheetContainerView.trailingAnchor),
            contentContainerView.bottomAnchor.constraint(equalTo: sheetContainerView.bottomAnchor),
        ])
    }

    @objc private func handleBackdropTap() {
        requestDismiss()
    }

    @objc private func handleGrabberTap() {
        requestDismiss()
    }

    private func requestDismiss() {
        guard !isAnimatingDismissal else { return }
        onRequestDismiss?()
    }

    @objc private func handleSheetPan(_ gesture: UIPanGestureRecognizer) {
        guard !isAnimatingDismissal else { return }
        if case .grid = drag { return }
        let translationY = gesture.translation(in: view).y
        let deltaY = gestureEnabled ? translationY : min(translationY, 0)
        let belowMedium = translation(for: currentDetent) + deltaY - translation(for: .medium)

        switch gesture.state {
        case .began, .changed:
            if deltaY > 0 {
                dismissKeyboardForSheetDrag()
            }
            drag = .handle(deltaY)
            applyDetentLayout()
            let dismissalDistance = max(fullHeight - translation(for: .medium), 1)
            let dismissProgress = min(max(0, belowMedium) / dismissalDistance, 1)
            backdropView.alpha = Layout.backdropAlpha * (1 - dismissProgress)
        case .cancelled, .failed:
            drag = nil
            setDetent(currentDetent, animated: true)
        case .ended:
            drag = nil
            if let target = currentDetent.target(
                deltaY: deltaY,
                velocityY: gesture.velocity(in: view).y,
                separation: translation(for: .medium) - translation(for: .large),
                gestureEnabled: gestureEnabled
            ) {
                setDetent(target, animated: true)
            } else {
                requestDismiss()
            }
        default:
            break
        }
    }

    private func dismissKeyboardForSheetDrag() {
        guard detentBeforeSearchFocus != nil else { return }
        // The drag owns the destination. Ending editing mustn't restore a
        // different detent underneath the finger.
        detentBeforeSearchFocus = nil
        view.endEditing(true)
    }

    private var fullHeight: CGFloat {
        max(0, view.bounds.height - view.safeAreaInsets.top - Layout.sheetTopInset)
    }

    private func applyDetentLayout() {
        // Lay out the actual viewport at each stop. Only an interactive pull
        // below the resting position should move its bottom offscreen.
        var top = translation(for: currentDetent)
        var pull: CGFloat = 0
        switch drag {
        case .handle(let delta):
            top = max(translation(for: .large), top + min(0, delta))
            pull = max(0, delta)
        case .grid(let distance):
            pull = distance
        case nil:
            break
        }
        sheetTopConstraint?.constant = Layout.sheetTopInset + top
        sheetBottomConstraint?.constant = -keyboardOverlap
        sheetContainerView.transform = CGAffineTransform(translationX: 0, y: pull)
    }

    private func transformForDismissal() -> CGAffineTransform {
        let distance = sheetContainerView.bounds.height + keyboardOverlap + view.safeAreaInsets.bottom + 24
        return CGAffineTransform(translationX: 0, y: distance)
    }

    private func translation(for detent: Detent) -> CGFloat {
        let availableHeight = max(0, fullHeight - keyboardOverlap)
        let visibleHeight = detent.visibleHeight(
            mediumRatio: mediumDetentRatio,
            largeRatio: largeDetentRatio,
            fullHeight: fullHeight,
            availableHeight: availableHeight
        )
        return max(0, availableHeight - visibleHeight)
    }
}

private final class KeyboardFrameTracker {
    static let shared = KeyboardFrameTracker()
    private(set) var endFrame: CGRect?
    private var observer: NSObjectProtocol?

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillChangeFrameNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let value = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
            self?.endFrame = value.cgRectValue
        }
    }
}
