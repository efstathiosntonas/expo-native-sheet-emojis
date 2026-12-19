import ExpoModulesCore
import UIKit

public class EmojiSheetModule: Module {
    private final class Presentation {
        let window: UIWindow
        let controller: SheetViewController
        let promise: Promise
        weak var previousKeyWindow: UIWindow?
        var dismissPromises: [Promise] = []

        init(window: UIWindow, controller: SheetViewController, promise: Promise) {
            self.window = window
            self.controller = controller
            self.promise = promise
            self.previousKeyWindow = window.windowScene?.keyWindow
        }
    }

    private var currentPresentation: Presentation?

    public func definition() -> ModuleDefinition {
        Name("EmojiSheet")

        Events("onSheetOpened")

        OnCreate {
            EmojiSheetUIView.warmCache()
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
            UserDefaults.standard.removeObject(forKey: "EmojiSheet_FrequentlyUsed")
        }

        AsyncFunction("clearSkinTonePreferences") {
            let defaults = UserDefaults.standard
            let allKeys = defaults.dictionaryRepresentation().keys
            for key in allKeys where key.hasPrefix("EmojiSkinTone_") {
                defaults.removeObject(forKey: key)
            }
        }

        View(EmojiSheetContentView.self) {
            Prop("theme") { (view, theme: String?) in
                let resolved: String
                if theme == "system" {
                    resolved = UITraitCollection.current.userInterfaceStyle == .dark ? "dark" : "light"
                } else {
                    resolved = theme ?? "light"
                }
                view.updateTheme(resolved)
            }
            Prop("categoryBarPosition") { (view, position: String?) in
                view.updateCategoryBarPosition(position ?? "top")
            }
            Prop("layoutDirection") { (view, direction: String?) in
                view.updateLayoutDirection(direction ?? "auto")
            }
            Prop("columns") { (view, columns: Int?) in
                view.updateColumns(columns ?? 7)
            }
            Prop("emojiSize") { (view, size: Double?) in
                view.updateEmojiSize(CGFloat(size ?? 32))
            }
            Prop("recentLimit") { (view, limit: Int?) in
                view.updateRecentLimit(limit ?? 30)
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
        guard currentPresentation == nil,
              let presenter = appContext?.utilities?.currentViewController(),
              let windowScene = presenter.viewIfLoaded?.window?.windowScene,
              windowScene.activationState == .foregroundActive
        else {
            promise.resolve(["cancelled": true])
            return
        }

        let themeString = options["theme"] as? String ?? "light"
        let isDark: Bool
        switch themeString {
        case "dark":
            isDark = true
        case "system":
            isDark = UITraitCollection.current.userInterfaceStyle == .dark
        default:
            isDark = false
        }

        // Parse new options
        let snapPoints = (options["snapPoints"] as? [Double]) ?? [0.5, 1.0]
        let columns = (options["columns"] as? Int) ?? 7
        let emojiSize = options["emojiSize"] as? Double ?? 32
        let showSearch = (options["showSearch"] as? Bool) ?? true
        let showRecents = (options["showRecents"] as? Bool) ?? true
        let enableSkinTones = (options["enableSkinTones"] as? Bool) ?? true
        let enableHaptics = (options["enableHaptics"] as? Bool) ?? true
        let enableAnimations = (options["enableAnimations"] as? Bool) ?? false
        let recentLimit = (options["recentLimit"] as? Int) ?? 30
        let gestureEnabled = (options["gestureEnabled"] as? Bool) ?? true
        let backdropOpacity = options["backdropOpacity"] as? Double ?? (isDark ? 0.4 : 0.22)
        let categoryBarPosition = (options["categoryBarPosition"] as? String) ?? "top"
        let layoutDirection = (options["layoutDirection"] as? String) ?? "auto"
        let categoryNames = options["categoryNames"] as? [String: String]
        let excludeEmojis = Set((options["excludeEmojis"] as? [String]) ?? [])

        // Resolve colors from options or defaults
        let bgColor = parseColor(options["backgroundColor"] as? String) ?? (isDark
            ? UIColor(red: 0.1, green: 0.1, blue: 0.18, alpha: 1)
            : .white)
        let searchBgColor = parseColor(options["searchBarBackgroundColor"] as? String) ?? (isDark
            ? UIColor(red: 0.16, green: 0.18, blue: 0.22, alpha: 1)
            : UIColor(red: 0.94, green: 0.94, blue: 0.94, alpha: 1))
        let searchTextColor = parseColor(options["searchTextColor"] as? String)
        let placeholderTextColor = parseColor(options["placeholderTextColor"] as? String)
        let selectionColor = parseColor(options["selectionColor"] as? String)
        let textColor = parseColor(options["textColor"] as? String) ?? (isDark ? .white : .black)
        let textSecondaryColor = parseColor(options["textSecondaryColor"] as? String) ?? (isDark
            ? UIColor(white: 1, alpha: 0.6)
            : UIColor(white: 0, alpha: 0.5))
        let accentColor = parseColor(options["accentColor"] as? String) ?? UIColor(red: 0.918, green: 0.271, blue: 0.471, alpha: 1)
        let dividerColor = parseColor(options["dividerColor"] as? String) ?? (isDark
            ? UIColor(white: 1, alpha: 0.15)
            : UIColor(red: 0.878, green: 0.878, blue: 0.878, alpha: 1))
        let categoryIconColor = parseColor(options["categoryIconColor"] as? String) ?? textSecondaryColor
        let categoryActiveIconColor = parseColor(options["categoryActiveIconColor"] as? String)
        let categoryActiveBackgroundColor = parseColor(options["categoryActiveBackgroundColor"] as? String)
        let handleColor = parseColor(options["handleColor"] as? String)
        let categoryBarBackgroundColor = parseColor(options["categoryBarBackgroundColor"] as? String)

        let customTheme = EmojiSheetTheme(
            backgroundColor: bgColor,
            searchBarBackgroundColor: searchBgColor,
            textColor: textColor,
            textSecondaryColor: textSecondaryColor,
            dividerColor: dividerColor,
            accentColor: accentColor,
            categoryIconColor: categoryIconColor,
            categoryActiveIconColor: categoryActiveIconColor,
            categoryActiveBackgroundColor: categoryActiveBackgroundColor,
            handleColor: handleColor,
            categoryBarBackgroundColor: categoryBarBackgroundColor,
            searchTextColor: searchTextColor,
            placeholderTextColor: placeholderTextColor,
            selectionColor: selectionColor
        )

        // Create a dedicated window above the main app window
        let backdropColor = UIColor.black.withAlphaComponent(backdropOpacity)

        let window = UIWindow(windowScene: windowScene)
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear

        // Build the emoji picker
        let pickerView = EmojiSheetUIView(isModal: true)
        if let sp = options["searchPlaceholder"] as? String { pickerView.searchPlaceholder = sp }
        if let nr = options["noResultsText"] as? String { pickerView.noResultsText = nr }
        pickerView.columns = columns
        pickerView.emojiSize = CGFloat(emojiSize)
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
        pickerView.applyCustomTheme(customTheme)

        let sheetVC = SheetViewController(
            backdropColor: backdropColor,
            sheetBackgroundColor: bgColor,
            theme: customTheme
        )
        let mediumRatio = min(max(CGFloat(snapPoints.first ?? 0.5), 0.05), 1)
        let largeRatio = min(max(CGFloat(snapPoints.dropFirst().first ?? 1.0), mediumRatio), 1)
        sheetVC.mediumDetentRatio = mediumRatio
        sheetVC.largeDetentRatio = largeRatio
        sheetVC.gestureEnabled = gestureEnabled
        sheetVC.embedPickerView(pickerView)
        let presentation = Presentation(window: window, controller: sheetVC, promise: promise)
        currentPresentation = presentation
        let presentationId = options["presentationId"] as? String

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
        guard currentPresentation === presentation else { return }
        // Only the first close starts the animation. All dismiss callers wait for its completion.
        presentation.controller.dismissSheet { [weak self, weak presentation] in
            guard let self, let presentation, self.currentPresentation === presentation else { return }
            let window = presentation.window
            let wasKey = window.isKeyWindow
            window.isHidden = true
            window.rootViewController = nil
            if wasKey, let scene = window.windowScene, scene.activationState == .foregroundActive,
               let previous = presentation.previousKeyWindow, previous.windowScene === scene, !previous.isHidden {
                previous.makeKey()
            }

            self.currentPresentation = nil
            presentation.promise.resolve(result)
            for promise in presentation.dismissPromises {
                promise.resolve()
            }
        }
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

private final class SheetViewController: UIViewController, UIGestureRecognizerDelegate {
    private enum Layout {
        static let backdropAlpha: CGFloat = 1
        static let dismissTranslationThreshold: CGFloat = 120
        static let dismissVelocityThreshold: CGFloat = 1200
        static let expandTranslationThreshold: CGFloat = 72
        static let collapseTranslationThreshold: CGFloat = 72
        static let expandVelocityThreshold: CGFloat = -400
        static let collapseVelocityThreshold: CGFloat = 700
        static let minimumMediumVisibleHeight: CGFloat = 360
        static let sheetCornerRadius: CGFloat = 16
        static let sheetTopInset: CGFloat = 8
        static let grabberHeight: CGFloat = 5
        static let grabberTopInset: CGFloat = 8
        static let grabberWidth: CGFloat = 40
        static let fullHeightPanActivationZone: CGFloat = 40
    }

    private enum Detent {
        case medium
        case large
    }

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
    private let backdropColor: UIColor
    private let sheetBackgroundColor: UIColor
    private let theme: EmojiSheetTheme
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

    init(backdropColor: UIColor, sheetBackgroundColor: UIColor, theme: EmojiSheetTheme) {
        self.backdropColor = backdropColor
        self.sheetBackgroundColor = sheetBackgroundColor
        self.theme = theme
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
            guard let self, finished, !self.isAnimatingDismissal else { return }
            self.onAppear?()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        if !hasPresented, !hasPreparedInitialState {
            hasPreparedInitialState = true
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
        if gestureEnabled {
            embeddedView.onSheetGesture = { [weak self] gesture in
                self?.handleGridGesture(gesture)
            }
        }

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

    private func handleGridGesture(_ gesture: EmojiGridView.SheetGesture) {
        guard !isAnimatingDismissal else { return }
        if case .handle = drag { return }
        switch gesture {
        case .expand:
            guard currentDetent != .large else { return }
            setDetent(.large, animated: true)
        case .pull(let distance):
            guard currentDetent == .large else { return }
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
            if distance >= max(fullHeight * 0.5, 1) || velocity >= 1400 {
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

        if currentDetent == .large {
            let location = panGesture.location(in: sheetContainerView)
            let activationHeight = Layout.grabberTopInset + Layout.grabberHeight + Layout.fullHeightPanActivationZone
            return location.y <= activationHeight
        }

        return true
    }

    private func setupViews() {
        view.backgroundColor = .clear

        backdropView.translatesAutoresizingMaskIntoConstraints = false
        backdropView.backgroundColor = backdropColor
        backdropView.alpha = 0

        if gestureEnabled {
            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleBackdropTap))
            backdropView.addGestureRecognizer(tapGesture)
        }

        sheetContainerView.translatesAutoresizingMaskIntoConstraints = false
        sheetContainerView.backgroundColor = sheetBackgroundColor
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
        grabberView.backgroundColor = theme.handleColor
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

        if gestureEnabled {
            let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handleSheetPan(_:)))
            panGesture.delegate = self
            sheetContainerView.addGestureRecognizer(panGesture)
            panGestureRecognizer = panGesture
        }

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
        let deltaY = gesture.translation(in: view).y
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
            let velocityY = gesture.velocity(in: view).y
            let shouldDismiss =
                belowMedium > Layout.dismissTranslationThreshold ||
                velocityY > Layout.dismissVelocityThreshold

            if shouldDismiss {
                requestDismiss()
            } else {
                let targetDetent: Detent

                switch currentDetent {
                case .medium:
                    let shouldExpand =
                        deltaY <= -Layout.expandTranslationThreshold ||
                        velocityY <= Layout.expandVelocityThreshold
                    targetDetent = shouldExpand ? .large : .medium
                case .large:
                    let shouldCollapse =
                        deltaY >= Layout.collapseTranslationThreshold ||
                        velocityY >= Layout.collapseVelocityThreshold
                    targetDetent = shouldCollapse ? .medium : .large
                }

                setDetent(targetDetent, animated: true)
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
        let visibleHeight = visibleHeight(for: detent, availableHeight: availableHeight, fullHeight: fullHeight)
        return max(0, availableHeight - visibleHeight)
    }

    private func visibleHeight(for detent: Detent, availableHeight: CGFloat, fullHeight: CGFloat) -> CGFloat {
        switch detent {
        case .large:
            let mediumVisibleHeight = max(
                Layout.minimumMediumVisibleHeight,
                fullHeight * mediumDetentRatio
            )
            return min(
                availableHeight,
                max(mediumVisibleHeight, fullHeight * largeDetentRatio)
            )
        case .medium:
            let visibleHeight = min(
                availableHeight,
                max(
                    Layout.minimumMediumVisibleHeight,
                    fullHeight * mediumDetentRatio
                )
            )
            return max(0, visibleHeight)
        }
    }
}
