import UIKit

protocol KeyboardGridDelegate: AnyObject {
    func gridDidTriggerKey(_ action: KeyAction, fromView: UIView, event: UIEvent?)
    func gridDidInsertLongPressText(_ text: String)
    func gridDidCompleteSwipe(points: [CGPoint], keyFrames: [Character: CGRect], width: CGFloat)
    func gridDidMoveCursor(offset: Int)
    func gridDidSwipeDeleteWord()
    func gridDidToggleOneHandedSide()
    func gridDidExitOneHanded()
}

final class KeyboardGridView: UIView {
    weak var delegate: KeyboardGridDelegate?

    private let keysContainer = UIView()
    private let swipeTrailView = SwipeTrailView()
    private let popupBubble = KeyPopupBubbleView()
    private let longPressPicker = LongPressPickerView()

    // One-handed side rail
    private let sideRail = UIStackView()
    private let expandButton = UIButton(type: .system)
    private let flipSideButton = UIButton(type: .system)

    private var rows: [[KeySpec]] = []
    private var keyViews: [[KeyView]] = []
    private var letterKeyFrames: [Character: CGRect] = [:]

    private var theme: KeyboardTheme = .lightBase
    private var settingsData: KeyboardSettingsData = KeyboardSettings.shared.data
    private var currentPage: KeyboardPage = .letters

    // Active touch tracking
    private var activeTouch: UITouch?
    private var activeKeyView: KeyView?
    private var touchStartPoint: CGPoint = .zero
    private var isGliding = false
    private var glidePoints: [CGPoint] = []
    private var isSpacebarSliding = false
    private var spacebarAnchorX: CGFloat = 0
    private var isBackspaceSwiping = false
    private var isShowingLongPressPicker = false

    private var longPressTimer: Timer?
    private var backspaceRepeatTimer: Timer?
    private var didRepeatBackspace = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        clipsToBounds = false
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        keysContainer.isUserInteractionEnabled = false
        keysContainer.clipsToBounds = false
        addSubview(keysContainer)

        swipeTrailView.isUserInteractionEnabled = false
        addSubview(swipeTrailView)

        popupBubble.isHidden = true
        addSubview(popupBubble)

        longPressPicker.isHidden = true
        addSubview(longPressPicker)

        // One-handed side rail
        sideRail.axis = .vertical
        sideRail.distribution = .equalCentering
        sideRail.alignment = .center
        sideRail.spacing = 18
        sideRail.isHidden = true
        addSubview(sideRail)

        let cfg = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        expandButton.setImage(UIImage(systemName: "arrow.up.left.and.arrow.down.right", withConfiguration: cfg), for: .normal)
        expandButton.addTarget(self, action: #selector(didTapExpand), for: .touchUpInside)

        flipSideButton.setImage(UIImage(systemName: "arrow.left.arrow.right", withConfiguration: cfg), for: .normal)
        flipSideButton.addTarget(self, action: #selector(didTapFlipSide), for: .touchUpInside)

        sideRail.addArrangedSubview(expandButton)
        sideRail.addArrangedSubview(flipSideButton)
    }

    func configure(
        rows: [[KeySpec]],
        page: KeyboardPage,
        theme: KeyboardTheme,
        settings: KeyboardSettingsData
    ) {
        self.rows = rows
        self.currentPage = page
        self.theme = theme
        self.settingsData = settings

        keyViews.flatMap { $0 }.forEach { $0.removeFromSuperview() }
        keyViews.removeAll()

        for row in rows {
            var viewsRow: [KeyView] = []
            for spec in row {
                let kv = KeyView(spec: spec, theme: theme)
                keysContainer.addSubview(kv)
                viewsRow.append(kv)
            }
            keyViews.append(viewsRow)
        }

        swipeTrailView.applyTheme(theme)
        expandButton.tintColor = theme.secondaryText
        flipSideButton.tintColor = theme.secondaryText
        setNeedsLayout()
    }

    func applyTheme(_ theme: KeyboardTheme, settings: KeyboardSettingsData) {
        self.theme = theme
        self.settingsData = settings
        keyViews.flatMap { $0 }.forEach { $0.applyTheme(theme) }
        swipeTrailView.applyTheme(theme)
        expandButton.tintColor = theme.secondaryText
        flipSideButton.tintColor = theme.secondaryText
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let fullW = bounds.width
        let fullH = bounds.height
        guard fullW > 0, fullH > 0, !rows.isEmpty else { return }

        let sidePad: CGFloat = settingsData.fullBleedMode ? 0.5 : 4.0
        let topPad: CGFloat = settingsData.fullBleedMode ? 1.5 : 4.0
        let bottomPad: CGFloat = settingsData.fullBleedMode ? 1.0 : 4.0

        let containerFrame: CGRect
        switch settingsData.oneHandedMode {
        case .off:
            sideRail.isHidden = true
            containerFrame = CGRect(
                x: sidePad,
                y: topPad,
                width: fullW - sidePad * 2,
                height: fullH - topPad - bottomPad
            )
        case .left:
            let w = fullW * 0.82
            containerFrame = CGRect(x: sidePad, y: topPad, width: w - sidePad, height: fullH - topPad - bottomPad)
            sideRail.isHidden = false
            sideRail.frame = CGRect(x: w + 4, y: fullH * 0.22, width: fullW - w - 8, height: fullH * 0.56)
        case .right:
            let w = fullW * 0.82
            let railW = fullW - w
            containerFrame = CGRect(x: railW, y: topPad, width: w - sidePad, height: fullH - topPad - bottomPad)
            sideRail.isHidden = false
            sideRail.frame = CGRect(x: 4, y: fullH * 0.22, width: railW - 8, height: fullH * 0.56)
        }

        keysContainer.frame = containerFrame
        swipeTrailView.frame = bounds

        let rowCount = CGFloat(rows.count)
        let rowHeight = containerFrame.height / max(rowCount, 1)
        letterKeyFrames.removeAll()

        for (rIdx, viewsRow) in keyViews.enumerated() {
            let totalWeight = viewsRow.reduce(CGFloat(0)) { $0 + $1.spec.widthWeight }
            // Stagger home row (ASDFGHJKL) cleanly by half a key like standard QWERTY
            let isHomeRow = (currentPage == .letters && viewsRow.count == 9)
            let horizontalInset: CGFloat = isHomeRow ? (containerFrame.width * 0.048) : 0
            let usableW = containerFrame.width - horizontalInset * 2
            var cursorX = horizontalInset
            let y = CGFloat(rIdx) * rowHeight

            for kv in viewsRow {
                let w = (kv.spec.widthWeight / max(totalWeight, 1)) * usableW
                let frame = CGRect(x: cursorX, y: y, width: w, height: rowHeight)
                kv.frame = frame
                if case .character(let ch) = kv.spec.action, ch.count == 1, let c = ch.lowercased().first, c.isLetter {
                    letterKeyFrames[c] = convert(frame, from: keysContainer)
                }
                cursorX += w
            }
        }
    }

    // MARK: - Touch Handling (Rollover + Glide + Spacebar Trackpad + Backspace Swipe + Long Press)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let pt = touch.location(in: self)

        // Rollover typing: if another finger is currently holding a regular/zhuyin key, commit it immediately!
        if let existingTouch = activeTouch, existingTouch !== touch, let prevKey = activeKeyView {
            if !isGliding && !isSpacebarSliding && !isShowingLongPressPicker && !isBackspaceSwiping {
                switch prevKey.spec.action {
                case .character, .zhuyin:
                    delegate?.gridDidTriggerKey(prevKey.spec.action, fromView: self, event: event)
                default:
                    break
                }
            }
            resetActiveInteraction()
        }

        guard let kv = hitKey(at: pt) else { return }
        activeTouch = touch
        activeKeyView = kv
        touchStartPoint = pt
        isGliding = false
        isSpacebarSliding = false
        isBackspaceSwiping = false
        isShowingLongPressPicker = false
        didRepeatBackspace = false
        glidePoints = [pt]

        kv.setPressed(true)
        showPopupIfNeeded(for: kv)

        if kv.spec.action == .backspace {
            startBackspaceRepeat()
        } else if !kv.spec.alternatives.isEmpty {
            startLongPressTimer(for: kv)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch), let kv = activeKeyView else { return }
        let pt = touch.location(in: self)
        let dx = pt.x - touchStartPoint.x
        let dy = pt.y - touchStartPoint.y
        let dist = hypot(dx, dy)

        // 1. Long-press accent picker drag
        if isShowingLongPressPicker {
            longPressPicker.updateSelection(at: pt)
            return
        }

        // 2. Spacebar cursor control
        if kv.spec.action == .space && settingsData.spacebarCursorControl {
            if !isSpacebarSliding && abs(dx) > 12 {
                isSpacebarSliding = true
                spacebarAnchorX = pt.x
                hidePopups()
            }
            if isSpacebarSliding {
                let step: CGFloat = 10.0
                let delta = pt.x - spacebarAnchorX
                if abs(delta) >= step {
                    let steps = Int(delta / step)
                    spacebarAnchorX += CGFloat(steps) * step
                    delegate?.gridDidMoveCursor(offset: steps)
                }
                return
            }
        }

        // 3. Backspace swipe-left word delete
        if kv.spec.action == .backspace {
            if !isBackspaceSwiping && dx < -34 {
                isBackspaceSwiping = true
                stopBackspaceRepeat()
                delegate?.gridDidSwipeDeleteWord()
                touchStartPoint = pt
                return
            } else if isBackspaceSwiping && dx < -32 {
                delegate?.gridDidSwipeDeleteWord()
                touchStartPoint = pt
                return
            }
            return
        }

        // 4. Glide / Swipe typing (letters page, started on a letter key)
        if currentPage == .letters,
           settingsData.glideTypingEnabled,
           case .character(let ch) = kv.spec.action,
           ch.count == 1,
           ch.first?.isLetter == true {
            if !isGliding && dist > 18 {
                isGliding = true
                cancelTimers()
                hidePopups()
                kv.setPressed(false)
            }
            if isGliding {
                if let last = glidePoints.last, hypot(pt.x - last.x, pt.y - last.y) >= 4 {
                    glidePoints.append(pt)
                    swipeTrailView.update(points: glidePoints)
                }
                return
            }
        }

        // 5. Finger slid slightly onto an adjacent key (tap correction before lift)
        if dist > 12 {
            cancelTimers()
            if let newKv = hitKey(at: pt), newKv !== kv {
                kv.setPressed(false)
                activeKeyView = newKv
                newKv.setPressed(true)
                showPopupIfNeeded(for: newKv)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch) else { return }

        if isShowingLongPressPicker {
            if let chosen = longPressPicker.selectedOption {
                delegate?.gridDidInsertLongPressText(chosen)
            }
        } else if isGliding {
            swipeTrailView.fadeOutAndClear()
            delegate?.gridDidCompleteSwipe(
                points: glidePoints,
                keyFrames: letterKeyFrames,
                width: keysContainer.bounds.width
            )
        } else if isSpacebarSliding || isBackspaceSwiping {
            // Already handled continuously during drag
        } else if let kv = activeKeyView {
            if kv.spec.action == .backspace && didRepeatBackspace {
                // Already repeated during hold
            } else {
                delegate?.gridDidTriggerKey(kv.spec.action, fromView: self, event: event)
            }
        }

        resetActiveInteraction()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        swipeTrailView.fadeOutAndClear()
        resetActiveInteraction()
    }

    // MARK: - Helpers

    private func hitKey(at pointInSelf: CGPoint) -> KeyView? {
        let localPt = convert(pointInSelf, to: keysContainer)
        // First exact hit
        for row in keyViews {
            for kv in row {
                if kv.frame.contains(localPt) {
                    return kv
                }
            }
        }
        // Fallback nearest key inside container (for edges / row gaps)
        guard keysContainer.bounds.insetBy(dx: -12, dy: -8).contains(localPt) else { return nil }
        var best: KeyView?
        var bestDist = CGFloat.greatestFiniteMagnitude
        for row in keyViews {
            for kv in row {
                let d = hypot(kv.center.x - localPt.x, kv.center.y - localPt.y)
                if d < bestDist {
                    bestDist = d
                    best = kv
                }
            }
        }
        return best
    }

    private func showPopupIfNeeded(for kv: KeyView) {
        guard settingsData.keyPopupPreview else { return }
        switch kv.spec.action {
        case .character, .zhuyin:
            break
        default:
            popupBubble.isHidden = true
            return
        }
        let anchorInSelf = convert(kv.frame, from: keysContainer)
        popupBubble.configure(text: kv.spec.label, theme: theme, anchorFrame: anchorInSelf, in: bounds)
        popupBubble.isHidden = false
        bringSubviewToFront(popupBubble)
    }

    private func hidePopups() {
        popupBubble.isHidden = true
        longPressPicker.isHidden = true
    }

    private func startLongPressTimer(for kv: KeyView) {
        longPressTimer?.invalidate()
        longPressTimer = Timer.scheduledTimer(withTimeInterval: 0.34, repeats: false) { [weak self] _ in
            guard let self = self, self.activeKeyView === kv, !self.isGliding else { return }
            self.isShowingLongPressPicker = true
            self.popupBubble.isHidden = true
            let anchor = self.convert(kv.frame, from: self.keysContainer)
            self.longPressPicker.configure(
                options: kv.spec.alternatives,
                theme: self.theme,
                anchorFrame: anchor,
                in: self.bounds
            )
            self.longPressPicker.isHidden = false
            self.bringSubviewToFront(self.longPressPicker)
        }
    }

    private func startBackspaceRepeat() {
        stopBackspaceRepeat()
        longPressTimer = Timer.scheduledTimer(withTimeInterval: 0.38, repeats: false) { [weak self] _ in
            guard let self = self, !self.isBackspaceSwiping else { return }
            self.didRepeatBackspace = true
            self.delegate?.gridDidTriggerKey(.backspace, fromView: self, event: nil)
            self.backspaceRepeatTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                guard let self = self, !self.isBackspaceSwiping else { return }
                self.delegate?.gridDidTriggerKey(.backspace, fromView: self, event: nil)
            }
        }
    }

    private func stopBackspaceRepeat() {
        backspaceRepeatTimer?.invalidate()
        backspaceRepeatTimer = nil
    }

    private func cancelTimers() {
        longPressTimer?.invalidate()
        longPressTimer = nil
        stopBackspaceRepeat()
    }

    private func resetActiveInteraction() {
        cancelTimers()
        activeKeyView?.setPressed(false)
        activeKeyView = nil
        activeTouch = nil
        isGliding = false
        isSpacebarSliding = false
        isBackspaceSwiping = false
        isShowingLongPressPicker = false
        glidePoints.removeAll()
        hidePopups()
    }

    @objc private func didTapExpand() {
        delegate?.gridDidExitOneHanded()
    }

    @objc private func didTapFlipSide() {
        delegate?.gridDidToggleOneHandedSide()
    }
}
