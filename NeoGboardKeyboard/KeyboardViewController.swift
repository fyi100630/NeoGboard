import UIKit

final class KeyboardViewController: UIInputViewController {
    private enum ActivePanel {
        case keyboard
        case zhuyinDrawer
        case clipboard
        case emoji
        case settings
    }

    private struct AutoCorrectRecord {
        let original: String
        let corrected: String
        let trailing: String
    }

    // Full-bleed background stack
    private let backgroundImageView = UIImageView()
    private let backgroundDimView = UIView()
    private let gradientLayer = CAGradientLayer()

    // Core UI views
    private let toolbarView = TopToolbarView()
    private let gridView = KeyboardGridView()
    private let zhuyinDrawer = ZhuyinCandidateDrawerView()
    private let clipboardPanel = ClipboardPanelView()
    private let emojiPanel = EmojiPanelView()
    private let settingsPanel = SettingsPanelView()

    private var heightConstraint: NSLayoutConstraint?
    private var toolbarHeightConstraint: NSLayoutConstraint?

    // Keyboard state
    private var currentPage: KeyboardPage = .zhuyin
    private var shiftState: ShiftState = .off
    private var activePanel: ActivePanel = .keyboard
    private var lastShiftTapTime: TimeInterval = 0
    private var lastSpaceTapTime: TimeInterval = 0

    // Zhuyin & Japanese composing state
    private var currentZhuyinCandidates: [ZhuyinCandidate] = []
    private var currentZhuyinAssociations: [String] = []
    private var japaneseRomajiBuffer: String = ""

    // Android Gboard English Auto-Correct state
    private var currentAutoCorrectResult = AutoCorrectResult(stripItems: [], primaryIndex: nil, autoCommitWord: nil)
    private var lastAutoCorrection: AutoCorrectRecord?
    private var lastInsertedViaSmartCommit = false
    private var lastSwipedWordLength: Int = 0
    private var suppressAutoCorrectForWord: String?

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let selectionHaptic = UISelectionFeedbackGenerator()

    private let toolbarHeight: CGFloat = 44

    override func viewDidLoad() {
        super.viewDidLoad()
        currentPage = (KeyboardSettings.shared.data.inputLanguage == .zhuyin) ? .zhuyin : .letters
        setupViews()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleSettingsChanged),
            name: KeyboardSettings.didChangeNotification,
            object: nil
        )
        applySettingsAndTheme()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applySettingsAndTheme()
        syncShiftWithContext()

        if KeyboardSettings.shared.data.inputLanguage == .zhuyin {
            DispatchQueue.global(qos: .userInitiated).async {
                ZhuyinEngine.shared.ensureLoaded()
            }
        }

        if !ZhuyinEngine.shared.isComposing,
           ClipboardStore.shared.captureSystemClipboardIfNeeded(hasFullAccess: hasFullAccess),
           let latest = ClipboardStore.shared.items.first?.text {
            toolbarView.showQuickPasteChip(latest)
        } else {
            refreshCandidatesAndPredictions()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        gradientLayer.frame = view.bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            applySettingsAndTheme()
        }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        syncShiftWithContext()
        if !ZhuyinEngine.shared.isComposing {
            refreshCandidatesAndPredictions()
        }
        rebuildGrid()
    }

    // MARK: - View Setup

    private func setupViews() {
        // 1. Gradient & Full-Bleed Photo Background (spans Toolbar + Keys seamlessly)
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        view.layer.insertSublayer(gradientLayer, at: 0)

        backgroundImageView.contentMode = .scaleAspectFill
        backgroundImageView.clipsToBounds = true
        backgroundImageView.translatesAutoresizingMaskIntoConstraints = false
        backgroundImageView.isHidden = true
        view.addSubview(backgroundImageView)

        backgroundDimView.translatesAutoresizingMaskIntoConstraints = false
        backgroundDimView.isUserInteractionEnabled = false
        backgroundDimView.isHidden = true
        view.addSubview(backgroundDimView)

        // 2. Top Toolbar
        toolbarView.delegate = self
        toolbarView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(toolbarView)

        // 3. Main Keyboard Grid
        gridView.delegate = self
        gridView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(gridView)

        // 4. Overlay Panels
        zhuyinDrawer.delegate = self
        zhuyinDrawer.translatesAutoresizingMaskIntoConstraints = false
        zhuyinDrawer.isHidden = true
        view.addSubview(zhuyinDrawer)

        clipboardPanel.delegate = self
        clipboardPanel.translatesAutoresizingMaskIntoConstraints = false
        clipboardPanel.isHidden = true
        view.addSubview(clipboardPanel)

        emojiPanel.delegate = self
        emojiPanel.translatesAutoresizingMaskIntoConstraints = false
        emojiPanel.isHidden = true
        view.addSubview(emojiPanel)

        settingsPanel.delegate = self
        settingsPanel.translatesAutoresizingMaskIntoConstraints = false
        settingsPanel.isHidden = true
        view.addSubview(settingsPanel)

        let hc = view.heightAnchor.constraint(equalToConstant: desiredKeyboardHeight())
        hc.priority = UILayoutPriority(999)
        heightConstraint = hc

        let thc = toolbarView.heightAnchor.constraint(equalToConstant: toolbarHeight)
        toolbarHeightConstraint = thc

        NSLayoutConstraint.activate([
            hc,

            backgroundImageView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundImageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            backgroundDimView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundDimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundDimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backgroundDimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            toolbarView.topAnchor.constraint(equalTo: view.topAnchor),
            toolbarView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            toolbarView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            thc,

            gridView.topAnchor.constraint(equalTo: toolbarView.bottomAnchor),
            gridView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            gridView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            gridView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            zhuyinDrawer.topAnchor.constraint(equalTo: toolbarView.bottomAnchor),
            zhuyinDrawer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            zhuyinDrawer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            zhuyinDrawer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            clipboardPanel.topAnchor.constraint(equalTo: toolbarView.bottomAnchor),
            clipboardPanel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            clipboardPanel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            clipboardPanel.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emojiPanel.topAnchor.constraint(equalTo: toolbarView.bottomAnchor),
            emojiPanel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emojiPanel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emojiPanel.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            settingsPanel.topAnchor.constraint(equalTo: toolbarView.bottomAnchor),
            settingsPanel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            settingsPanel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            settingsPanel.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    // MARK: - Theme & Layout Sync

    private func resolvedTheme() -> KeyboardTheme {
        KeyboardTheme.resolve(
            settings: KeyboardSettings.shared.data,
            interfaceStyle: traitCollection.userInterfaceStyle
        )
    }

    private func currentToolbarHeight() -> CGFloat {
        toolbarView.isShowingPhoneticRow ? 58 : toolbarHeight
    }

    private func desiredKeyboardHeight() -> CGFloat {
        let cfg = KeyboardSettings.shared.data
        let tbH = currentToolbarHeight()
        let rowCount: CGFloat
        let effectiveRowHeight: CGFloat
        if currentPage == .zhuyin {
            rowCount = 5.0
            effectiveRowHeight = cfg.heightPreset.rowHeight * 0.90
        } else if currentPage == .letters && cfg.showNumberRow {
            rowCount = 5.0
            effectiveRowHeight = cfg.heightPreset.rowHeight * 0.94
        } else {
            rowCount = 4.0
            effectiveRowHeight = cfg.heightPreset.rowHeight
        }
        let gridH = rowCount * effectiveRowHeight + (cfg.fullBleedMode ? 3.0 : 8.0)
        if activePanel != .keyboard {
            return max(tbH + gridH, 304)
        }
        return tbH + gridH
    }

    private func updateLayoutHeights() {
        toolbarHeightConstraint?.constant = currentToolbarHeight()
        heightConstraint?.constant = desiredKeyboardHeight()
    }

    @objc private func handleSettingsChanged() {
        let lang = KeyboardSettings.shared.data.inputLanguage
        if currentPage == .zhuyin && lang != .zhuyin {
            currentPage = .letters
        } else if currentPage == .letters && lang == .zhuyin {
            currentPage = .zhuyin
        }
        applySettingsAndTheme()
    }

    private func applySettingsAndTheme() {
        let theme = resolvedTheme()

        updateLayoutHeights()
        gradientLayer.frame = view.bounds

        if theme.usesPhotoBackground, let photo = KeyboardSettings.shared.loadCustomBackgroundImage() {
            backgroundImageView.image = photo
            backgroundImageView.isHidden = false
            backgroundDimView.backgroundColor = UIColor.black.withAlphaComponent(theme.backgroundDim)
            backgroundDimView.isHidden = false
            gradientLayer.isHidden = true
            view.backgroundColor = .black
            view.sendSubviewToBack(backgroundDimView)
            view.sendSubviewToBack(backgroundImageView)
        } else if let grad = theme.gradientColors {
            backgroundImageView.isHidden = true
            backgroundDimView.isHidden = true
            gradientLayer.isHidden = false
            gradientLayer.colors = grad.map { $0.cgColor }
            view.backgroundColor = theme.background
        } else {
            backgroundImageView.isHidden = true
            backgroundDimView.isHidden = true
            gradientLayer.isHidden = true
            view.backgroundColor = theme.background
        }

        toolbarView.applyTheme(theme)
        rebuildGrid()

        switch activePanel {
        case .zhuyinDrawer:
            let items = ZhuyinEngine.shared.isComposing
                ? currentZhuyinCandidates.map { $0.text }
                : currentZhuyinAssociations
            zhuyinDrawer.reload(candidates: items, theme: theme)
        case .clipboard:
            clipboardPanel.reload(hasFullAccess: hasFullAccess, theme: theme)
        case .emoji:
            emojiPanel.applyTheme(theme)
        case .settings:
            settingsPanel.reload(theme: theme)
        case .keyboard:
            break
        }
        updateToolbarPanelHighlight()
    }

    private func nextLanguageInCycle() -> InputLanguage {
        let cfg = KeyboardSettings.shared.data
        let enabled = cfg.enabledLanguages.isEmpty ? [InputLanguage.zhuyin, .english] : cfg.enabledLanguages
        if let idx = enabled.firstIndex(of: cfg.inputLanguage) {
            return enabled[(idx + 1) % enabled.count]
        }
        return enabled.first ?? .zhuyin
    }

    private func rebuildGrid() {
        let cfg = KeyboardSettings.shared.data
        let theme = resolvedTheme()
        let nextLang = nextLanguageInCycle()
        let badge = (cfg.enabledLanguages.count <= 1) ? cfg.inputLanguage.shortBadge : nextLang.shortBadge
        let rows = KeyboardLayouts.rows(
            page: currentPage,
            language: cfg.inputLanguage,
            nextLanguageBadge: badge,
            shiftState: shiftState,
            showNumberRow: cfg.showNumberRow,
            needsGlobeKey: needsInputModeSwitchKey,
            returnTitle: returnKeyTitle()
        )
        gridView.configure(rows: rows, page: currentPage, theme: theme, settings: cfg)
    }

    private func returnKeyTitle() -> String {
        switch textDocumentProxy.returnKeyType ?? .default {
        case .search, .google, .yahoo: return "搜尋"
        case .send: return "傳送"
        case .go: return "前往"
        case .done: return "完成"
        case .next: return "下一個"
        case .join: return "加入"
        default: return ""
        }
    }

    private func switchPanel(to panel: ActivePanel) {
        activePanel = (activePanel == panel && panel != .keyboard) ? .keyboard : panel
        gridView.isHidden = (activePanel != .keyboard)
        zhuyinDrawer.isHidden = (activePanel != .zhuyinDrawer)
        clipboardPanel.isHidden = (activePanel != .clipboard)
        emojiPanel.isHidden = (activePanel != .emoji)
        settingsPanel.isHidden = (activePanel != .settings)

        heightConstraint?.constant = desiredKeyboardHeight()
        let theme = resolvedTheme()
        switch activePanel {
        case .zhuyinDrawer:
            let items = ZhuyinEngine.shared.isComposing
                ? currentZhuyinCandidates.map { $0.text }
                : currentZhuyinAssociations
            zhuyinDrawer.reload(candidates: items, theme: theme)
        case .clipboard:
            clipboardPanel.reload(hasFullAccess: hasFullAccess, theme: theme)
        case .emoji:
            emojiPanel.applyTheme(theme)
        case .settings:
            settingsPanel.reload(theme: theme)
        case .keyboard:
            refreshCandidatesAndPredictions()
        }
        updateToolbarPanelHighlight()
    }

    private func updateToolbarPanelHighlight() {
        toolbarView.setActivePanelHighlight(
            emoji: activePanel == .emoji,
            clipboard: activePanel == .clipboard,
            settings: activePanel == .settings
        )
    }

    private func triggerHaptic(selection: Bool = false) {
        guard KeyboardSettings.shared.data.hapticFeedback, hasFullAccess else { return }
        if selection {
            selectionHaptic.selectionChanged()
        } else {
            lightHaptic.impactOccurred()
        }
    }

    // MARK: - Zhuyin Composing & Candidate Refresh

    private func refreshZhuyinUI() {
        let engine = ZhuyinEngine.shared
        if engine.isComposing {
            currentZhuyinAssociations = []
            currentZhuyinCandidates = engine.currentCandidates(limit: 40)
            let texts = currentZhuyinCandidates.map { $0.text }
            toolbarView.updateZhuyinCandidates(
                texts,
                phoneticText: engine.composingPhoneticText,
                drawerExpanded: activePanel == .zhuyinDrawer
            )
            if activePanel == .zhuyinDrawer {
                zhuyinDrawer.reload(candidates: texts, theme: resolvedTheme())
            }
            updateLayoutHeights()
        } else {
            currentZhuyinCandidates = []
            if activePanel == .zhuyinDrawer {
                switchPanel(to: .keyboard)
            }
            if KeyboardSettings.shared.data.nextWordPrediction,
               let before = textDocumentProxy.documentContextBeforeInput,
               !before.isEmpty {
                let assoc = engine.nextPhrasePredictions(after: before, limit: 10)
                currentZhuyinAssociations = assoc
                if !assoc.isEmpty {
                    toolbarView.updateZhuyinCandidates(assoc, phoneticText: "", drawerExpanded: false)
                    updateLayoutHeights()
                    return
                }
            }
            currentZhuyinAssociations = []
            toolbarView.updateZhuyinCandidates([], phoneticText: "", drawerExpanded: false)
            updateLayoutHeights()
        }
    }

    /// Commits the top Zhuyin auto-selected candidate if currently composing.
    private func flushZhuyinComposingIfNeeded() {
        let engine = ZhuyinEngine.shared
        guard engine.isComposing else { return }
        let top = currentZhuyinCandidates.first?.text ?? engine.composingPhoneticText
        let prev = textDocumentProxy.documentContextBeforeInput
        engine.reset()
        textDocumentProxy.insertText(top)
        engine.learn(phrase: top, previousText: prev)
        currentZhuyinCandidates = []
        if activePanel == .zhuyinDrawer {
            switchPanel(to: .keyboard)
        }
    }

    // MARK: - Context & Android English Auto-Correction Engine

    private func currentWordBeforeCursor() -> String {
        guard let before = textDocumentProxy.documentContextBeforeInput, !before.isEmpty else {
            return ""
        }
        var chars: [Character] = []
        for ch in before.reversed() {
            if ch.isLetter && ch.isASCII || ch == "'" {
                chars.append(ch)
            } else {
                break
            }
        }
        return String(chars.reversed())
    }

    private func previousCompletedWord() -> String? {
        guard let before = textDocumentProxy.documentContextBeforeInput, !before.isEmpty else {
            return nil
        }
        let trimmed = before.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(whereSeparator: { !($0.isLetter && $0.isASCII) && $0 != "'" })
        return parts.last.map(String.init)
    }

    private func shouldCapitalizeAtCursor() -> Bool {
        guard KeyboardSettings.shared.data.autoCapitalize else { return false }
        let capType = textDocumentProxy.autocapitalizationType ?? .sentences
        if capType == .none { return false }
        if capType == .allCharacters { return true }

        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if before.isEmpty { return true }

        let trimmed = before.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return true }
        if before.hasSuffix("\n") { return true }

        if let last = trimmed.last, ".!?。！？".contains(last), before.hasSuffix(" ") {
            return true
        }
        return false
    }

    private func syncShiftWithContext() {
        guard currentPage == .letters, shiftState != .capsLock else { return }
        let wantShift: ShiftState = shouldCapitalizeAtCursor() ? .shifted : .off
        if shiftState != wantShift {
            shiftState = wantShift
            rebuildGrid()
        }
    }

    private func refreshJapaneseUI() {
        if japaneseRomajiBuffer.isEmpty {
            toolbarView.updateSuggestions([], primaryIndex: nil)
            updateLayoutHeights()
            return
        }
        let converted = JapaneseRomajiEngine.shared.convert(japaneseRomajiBuffer)
        let items = [converted.hiragana, converted.katakana, japaneseRomajiBuffer]
        toolbarView.updateSuggestions(items, primaryIndex: 0)
        updateLayoutHeights()
    }

    private func flushJapaneseIfNeeded() {
        guard !japaneseRomajiBuffer.isEmpty else { return }
        let converted = JapaneseRomajiEngine.shared.convert(japaneseRomajiBuffer)
        textDocumentProxy.insertText(converted.hiragana)
        japaneseRomajiBuffer = ""
        refreshJapaneseUI()
    }

    private func refreshCandidatesAndPredictions() {
        let lang = KeyboardSettings.shared.data.inputLanguage
        if lang == .zhuyin && (currentPage == .zhuyin || ZhuyinEngine.shared.isComposing) {
            refreshZhuyinUI()
            return
        }
        if lang == .japanese && currentPage == .letters {
            refreshJapaneseUI()
            return
        }

        let cfg = KeyboardSettings.shared.data
        let word = currentWordBeforeCursor()

        if !word.isEmpty {
            let allowAuto = cfg.autoCorrectEnabled && (suppressAutoCorrectForWord != word.lowercased())
            let eval = WordDictionary.shared.evaluate(
                input: word,
                capitalized: shouldCapitalizeAtCursor(),
                autoCorrectEnabled: allowAuto
            )
            currentAutoCorrectResult = eval
            toolbarView.updateSuggestions(eval.stripItems, primaryIndex: eval.primaryIndex)
        } else {
            currentAutoCorrectResult = AutoCorrectResult(stripItems: [], primaryIndex: nil, autoCommitWord: nil)
            if cfg.nextWordPrediction {
                let prev = previousCompletedWord()
                let before = textDocumentProxy.documentContextBeforeInput ?? ""
                if !before.isEmpty && (before.hasSuffix(" ") || before.hasSuffix("\n")) {
                    let preds = WordDictionary.shared.nextWordPredictions(
                        after: prev,
                        capitalized: shouldCapitalizeAtCursor(),
                        limit: 3
                    )
                    toolbarView.updateSuggestions(preds, primaryIndex: nil)
                    return
                }
            }
            toolbarView.updateSuggestions([], primaryIndex: nil)
        }
    }

    private func applyAutoCorrectionIfNeeded(trailingBoundary: String) {
        let typed = currentWordBeforeCursor()
        guard !typed.isEmpty else {
            lastAutoCorrection = nil
            return
        }

        let prevWord = previousCompletedWord()

        if KeyboardSettings.shared.data.autoCorrectEnabled,
           suppressAutoCorrectForWord != typed.lowercased(),
           let corrected = currentAutoCorrectResult.autoCommitWord,
           corrected != typed {
            for _ in 0..<typed.count {
                textDocumentProxy.deleteBackward()
            }
            textDocumentProxy.insertText(corrected)
            lastAutoCorrection = AutoCorrectRecord(
                original: typed,
                corrected: corrected,
                trailing: trailingBoundary
            )
            WordDictionary.shared.learn(word: corrected, previousWord: prevWord)
        } else {
            lastAutoCorrection = nil
            WordDictionary.shared.learn(word: typed, previousWord: prevWord)
        }
        suppressAutoCorrectForWord = nil
    }

    private func tryUndoLastAutoCorrection() -> Bool {
        guard let record = lastAutoCorrection else { return false }
        let expectedSuffix = record.corrected + record.trailing
        guard let before = textDocumentProxy.documentContextBeforeInput,
              before.hasSuffix(expectedSuffix) else {
            lastAutoCorrection = nil
            return false
        }

        for _ in 0..<expectedSuffix.count {
            textDocumentProxy.deleteBackward()
        }
        textDocumentProxy.insertText(record.original)
        suppressAutoCorrectForWord = record.original.lowercased()
        lastAutoCorrection = nil
        return true
    }

    private func replaceCurrentWord(with replacement: String, appendSpace: Bool, isVerbatim: Bool) {
        let current = currentWordBeforeCursor()
        let prevWord = previousCompletedWord()
        for _ in 0..<current.count {
            textDocumentProxy.deleteBackward()
        }
        textDocumentProxy.insertText(appendSpace ? (replacement + " ") : replacement)
        WordDictionary.shared.learn(word: replacement, previousWord: prevWord)
        if isVerbatim {
            suppressAutoCorrectForWord = replacement.lowercased()
        } else {
            suppressAutoCorrectForWord = nil
        }
        lastAutoCorrection = nil
        lastInsertedViaSmartCommit = appendSpace
        lastSwipedWordLength = 0
        syncShiftWithContext()
        refreshCandidatesAndPredictions()
    }
}

// MARK: - KeyboardGridDelegate

extension KeyboardViewController: KeyboardGridDelegate {
    func gridDidTriggerKey(_ action: KeyAction, fromView: UIView, event: UIEvent?) {
        triggerHaptic()

        switch action {
        case .zhuyin(let symbol):
            lastAutoCorrection = nil
            lastInsertedViaSmartCommit = false
            lastSwipedWordLength = 0
            ZhuyinEngine.shared.inputSymbol(symbol)
            refreshZhuyinUI()

        case .character(let ch):
            if ZhuyinEngine.shared.isComposing {
                flushZhuyinComposingIfNeeded()
                textDocumentProxy.insertText(ch)
                refreshZhuyinUI()
                return
            }

            if KeyboardSettings.shared.data.inputLanguage == .japanese && currentPage == .letters {
                if ch.count == 1 && (ch.first?.isASCII == true && (ch.first?.isLetter == true || ch == "-")) {
                    japaneseRomajiBuffer.append(ch.lowercased())
                    refreshJapaneseUI()
                    return
                } else {
                    flushJapaneseIfNeeded()
                    textDocumentProxy.insertText(ch)
                    return
                }
            }

            let isPunctuation = ".,!?;:".contains(ch)
            if isPunctuation {
                if lastInsertedViaSmartCommit,
                   let before = textDocumentProxy.documentContextBeforeInput,
                   before.hasSuffix(" ") {
                    textDocumentProxy.deleteBackward()
                }
                applyAutoCorrectionIfNeeded(trailingBoundary: ch)
                textDocumentProxy.insertText(ch)
                lastInsertedViaSmartCommit = false
                lastSwipedWordLength = 0
            } else {
                lastAutoCorrection = nil
                lastInsertedViaSmartCommit = false
                lastSwipedWordLength = 0
                textDocumentProxy.insertText(ch)
            }

            if shiftState == .shifted {
                shiftState = .off
                rebuildGrid()
            }
            syncShiftWithContext()
            refreshCandidatesAndPredictions()

        case .space:
            if !japaneseRomajiBuffer.isEmpty {
                flushJapaneseIfNeeded()
                return
            }
            if ZhuyinEngine.shared.isComposing {
                switch ZhuyinEngine.shared.handleSpace() {
                case .markedFirstTone:
                    refreshZhuyinUI()
                case .commitTopCandidate(let text):
                    let prev = textDocumentProxy.documentContextBeforeInput
                    textDocumentProxy.insertText(text)
                    ZhuyinEngine.shared.learn(phrase: text, previousText: prev)
                    refreshZhuyinUI()
                case .insertSpace:
                    textDocumentProxy.insertText(" ")
                    refreshZhuyinUI()
                }
                return
            }

            let now = Date().timeIntervalSince1970
            let cfg = KeyboardSettings.shared.data
            let typed = currentWordBeforeCursor()

            if cfg.inputLanguage == .english,
               cfg.doubleSpacePeriod,
               typed.isEmpty,
               (now - lastSpaceTapTime) < 0.36,
               let before = textDocumentProxy.documentContextBeforeInput,
               before.hasSuffix(" "),
               before.count >= 2 {
                let prevChar = before[before.index(before.endIndex, offsetBy: -2)]
                if prevChar.isLetter || prevChar.isNumber {
                    textDocumentProxy.deleteBackward()
                    textDocumentProxy.insertText(". ")
                    lastSpaceTapTime = 0
                    lastAutoCorrection = nil
                    lastInsertedViaSmartCommit = false
                    syncShiftWithContext()
                    refreshCandidatesAndPredictions()
                    return
                }
            }

            lastSpaceTapTime = now
            applyAutoCorrectionIfNeeded(trailingBoundary: " ")
            textDocumentProxy.insertText(" ")
            lastInsertedViaSmartCommit = false
            lastSwipedWordLength = 0
            syncShiftWithContext()
            refreshCandidatesAndPredictions()

        case .backspace:
            lastInsertedViaSmartCommit = false

            if !japaneseRomajiBuffer.isEmpty {
                japaneseRomajiBuffer.removeLast()
                refreshJapaneseUI()
                return
            }

            // 1. Zhuyin composing backspace deletes phonetic symbols first
            if ZhuyinEngine.shared.handleBackspace() {
                refreshZhuyinUI()
                return
            }

            // 2. Undo last Android English auto-correction
            if tryUndoLastAutoCorrection() {
                syncShiftWithContext()
                refreshCandidatesAndPredictions()
                return
            }

            // 3. Undo entire last glide-typed English word
            if lastSwipedWordLength > 0 {
                for _ in 0..<lastSwipedWordLength {
                    textDocumentProxy.deleteBackward()
                }
                lastSwipedWordLength = 0
                syncShiftWithContext()
                refreshCandidatesAndPredictions()
                return
            }

            textDocumentProxy.deleteBackward()
            syncShiftWithContext()
            refreshCandidatesAndPredictions()

        case .shift:
            let now = Date().timeIntervalSince1970
            if (now - lastShiftTapTime) < 0.32 && shiftState != .capsLock {
                shiftState = .capsLock
            } else {
                shiftState = (shiftState == .off) ? .shifted : .off
            }
            lastShiftTapTime = now
            rebuildGrid()

        case .switchPage(let page):
            flushZhuyinComposingIfNeeded()
            currentPage = page
            heightConstraint?.constant = desiredKeyboardHeight()
            rebuildGrid()
            refreshCandidatesAndPredictions()

        case .switchLanguage:
            flushZhuyinComposingIfNeeded()
            flushJapaneseIfNeeded()
            var cfg = KeyboardSettings.shared.data
            let nextLang = nextLanguageInCycle()
            cfg.inputLanguage = nextLang
            KeyboardSettings.shared.data = cfg
            currentPage = (nextLang == .zhuyin) ? .zhuyin : .letters
            if nextLang == .zhuyin {
                ZhuyinEngine.shared.ensureLoaded()
            }
            updateLayoutHeights()
            syncShiftWithContext()
            rebuildGrid()
            refreshCandidatesAndPredictions()

        case .globe:
            if let event = event {
                handleInputModeList(from: fromView, with: event)
            } else {
                advanceToNextInputMode()
            }

        case .enter:
            if !japaneseRomajiBuffer.isEmpty {
                flushJapaneseIfNeeded()
                return
            }
            if ZhuyinEngine.shared.isComposing {
                flushZhuyinComposingIfNeeded()
                refreshZhuyinUI()
                return
            }
            applyAutoCorrectionIfNeeded(trailingBoundary: "\n")
            textDocumentProxy.insertText("\n")
            lastInsertedViaSmartCommit = false
            lastSwipedWordLength = 0
            syncShiftWithContext()
            refreshCandidatesAndPredictions()

        case .emoji:
            flushZhuyinComposingIfNeeded()
            switchPanel(to: .emoji)
        }
    }

    func gridDidInsertLongPressText(_ text: String) {
        triggerHaptic()
        flushZhuyinComposingIfNeeded()
        lastAutoCorrection = nil
        lastInsertedViaSmartCommit = false
        lastSwipedWordLength = 0
        textDocumentProxy.insertText(text)
        if shiftState == .shifted {
            shiftState = .off
            rebuildGrid()
        }
        refreshCandidatesAndPredictions()
    }

    func gridDidCompleteSwipe(points: [CGPoint], keyFrames: [Character: CGRect], width: CGFloat) {
        let results = SwipeEngine.shared.decode(
            points: points,
            keyFrames: keyFrames,
            keyboardWidth: width,
            capitalized: shouldCapitalizeAtCursor() || shiftState != .off,
            limit: 3
        )
        guard let topWord = results.first else { return }

        triggerHaptic()
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let needsLeadingSpace = !before.isEmpty && !before.hasSuffix(" ") && !before.hasSuffix("\n")
        let inserted = (needsLeadingSpace ? " " : "") + topWord

        textDocumentProxy.insertText(inserted)
        WordDictionary.shared.learn(word: topWord, previousWord: previousCompletedWord())

        lastAutoCorrection = nil
        lastInsertedViaSmartCommit = false
        lastSwipedWordLength = inserted.count

        if shiftState == .shifted {
            shiftState = .off
            rebuildGrid()
        }
        toolbarView.updateSuggestions(results, primaryIndex: 0)
    }

    func gridDidMoveCursor(offset: Int) {
        guard !ZhuyinEngine.shared.isComposing else { return }
        lastAutoCorrection = nil
        lastSwipedWordLength = 0
        textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
        triggerHaptic(selection: true)
    }

    func gridDidSwipeDeleteWord() {
        if ZhuyinEngine.shared.isComposing {
            ZhuyinEngine.shared.reset()
            refreshZhuyinUI()
            triggerHaptic()
            return
        }
        lastAutoCorrection = nil
        lastSwipedWordLength = 0
        triggerHaptic()
        guard let before = textDocumentProxy.documentContextBeforeInput, !before.isEmpty else {
            textDocumentProxy.deleteBackward()
            return
        }
        var count = 0
        var sawNonSpace = false
        for ch in before.reversed() {
            if ch.isWhitespace || ch.isNewline {
                if sawNonSpace { break }
                count += 1
            } else {
                sawNonSpace = true
                count += 1
            }
        }
        for _ in 0..<max(count, 1) {
            textDocumentProxy.deleteBackward()
        }
        syncShiftWithContext()
        refreshCandidatesAndPredictions()
    }

    func gridDidToggleOneHandedSide() {
        triggerHaptic()
        var cfg = KeyboardSettings.shared.data
        cfg.oneHandedMode = (cfg.oneHandedMode == .left) ? .right : .left
        KeyboardSettings.shared.data = cfg
    }

    func gridDidExitOneHanded() {
        triggerHaptic()
        var cfg = KeyboardSettings.shared.data
        cfg.oneHandedMode = .off
        KeyboardSettings.shared.data = cfg
    }
}

// MARK: - TopToolbarDelegate

extension KeyboardViewController: TopToolbarDelegate {
    func toolbarDidSelectSuggestion(_ suggestion: String, isVerbatim: Bool) {
        triggerHaptic()
        if !japaneseRomajiBuffer.isEmpty {
            textDocumentProxy.insertText(suggestion)
            japaneseRomajiBuffer = ""
            refreshJapaneseUI()
            return
        }
        let current = currentWordBeforeCursor()
        if !current.isEmpty {
            replaceCurrentWord(with: suggestion, appendSpace: true, isVerbatim: isVerbatim)
        } else {
            textDocumentProxy.insertText(suggestion + " ")
            WordDictionary.shared.learn(word: suggestion, previousWord: previousCompletedWord())
            lastInsertedViaSmartCommit = true
            syncShiftWithContext()
            refreshCandidatesAndPredictions()
        }
    }

    func toolbarDidSelectZhuyinCandidate(at index: Int) {
        handleZhuyinCandidateTap(at: index)
    }

    func toolbarDidToggleZhuyinDrawer() {
        triggerHaptic()
        if activePanel == .zhuyinDrawer {
            switchPanel(to: .keyboard)
        } else {
            switchPanel(to: .zhuyinDrawer)
        }
    }

    func toolbarDidTapEmoji() {
        triggerHaptic()
        flushZhuyinComposingIfNeeded()
        switchPanel(to: .emoji)
    }

    func toolbarDidTapClipboard() {
        triggerHaptic()
        flushZhuyinComposingIfNeeded()
        switchPanel(to: .clipboard)
    }

    func toolbarDidTapOneHanded() {
        triggerHaptic()
        var cfg = KeyboardSettings.shared.data
        switch cfg.oneHandedMode {
        case .off: cfg.oneHandedMode = .right
        case .right: cfg.oneHandedMode = .left
        case .left: cfg.oneHandedMode = .off
        }
        KeyboardSettings.shared.data = cfg
        if activePanel != .keyboard {
            switchPanel(to: .keyboard)
        }
    }

    func toolbarDidTapCycleTheme() {
        triggerHaptic()
        var cfg = KeyboardSettings.shared.data
        var cases = KeyboardThemeID.allCases
        if !KeyboardSettings.shared.hasCustomBackgroundImage {
            cases.removeAll { $0 == .customPhoto }
        }
        if let idx = cases.firstIndex(of: cfg.theme) {
            cfg.theme = cases[(idx + 1) % cases.count]
        } else {
            cfg.theme = .auto
        }
        KeyboardSettings.shared.data = cfg
    }

    func toolbarDidTapSettings() {
        triggerHaptic()
        flushZhuyinComposingIfNeeded()
        switchPanel(to: .settings)
    }

    func toolbarDidTapQuickPaste(_ text: String) {
        triggerHaptic()
        flushZhuyinComposingIfNeeded()
        textDocumentProxy.insertText(text)
        refreshCandidatesAndPredictions()
    }

    private func handleZhuyinCandidateTap(at index: Int) {
        triggerHaptic()
        let engine = ZhuyinEngine.shared
        let prev = textDocumentProxy.documentContextBeforeInput

        if engine.isComposing {
            guard index >= 0, index < currentZhuyinCandidates.count else { return }
            let chosen = currentZhuyinCandidates[index]
            let committed = engine.selectCandidate(chosen, previousText: prev)
            textDocumentProxy.insertText(committed)
            if !engine.isComposing && activePanel == .zhuyinDrawer {
                switchPanel(to: .keyboard)
            } else {
                refreshZhuyinUI()
            }
        } else {
            guard index >= 0, index < currentZhuyinAssociations.count else { return }
            let phrase = currentZhuyinAssociations[index]
            textDocumentProxy.insertText(phrase)
            engine.learn(phrase: phrase, previousText: prev)
            if activePanel == .zhuyinDrawer {
                switchPanel(to: .keyboard)
            } else {
                refreshZhuyinUI()
            }
        }
    }
}

// MARK: - Panel Delegates

extension KeyboardViewController: ZhuyinCandidateDrawerDelegate {
    func zhuyinDrawerDidSelectCandidate(at index: Int) {
        handleZhuyinCandidateTap(at: index)
    }

    func zhuyinDrawerDidRequestClose() {
        switchPanel(to: .keyboard)
    }
}

extension KeyboardViewController: ClipboardPanelDelegate {
    func clipboardPanelDidSelectText(_ text: String) {
        triggerHaptic()
        textDocumentProxy.insertText(text)
    }

    func clipboardPanelDidRequestClose() {
        switchPanel(to: .keyboard)
    }
}

extension KeyboardViewController: EmojiPanelDelegate {
    func emojiPanelDidSelect(_ text: String) {
        triggerHaptic()
        textDocumentProxy.insertText(text)
    }

    func emojiPanelDidTapBackspace() {
        triggerHaptic()
        textDocumentProxy.deleteBackward()
    }

    func emojiPanelDidRequestClose() {
        switchPanel(to: .keyboard)
    }
}

extension KeyboardViewController: SettingsPanelDelegate {
    func settingsPanelDidRequestClose() {
        switchPanel(to: .keyboard)
    }

    func settingsPanelHasFullAccess() -> Bool {
        hasFullAccess
    }
}
