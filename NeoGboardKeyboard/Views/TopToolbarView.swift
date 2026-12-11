import UIKit

protocol TopToolbarDelegate: AnyObject {
    func toolbarDidSelectSuggestion(_ suggestion: String, isVerbatim: Bool)
    func toolbarDidSelectZhuyinCandidate(at index: Int)
    func toolbarDidToggleZhuyinDrawer()
    func toolbarDidTapEmoji()
    func toolbarDidTapClipboard()
    func toolbarDidTapOneHanded()
    func toolbarDidTapCycleTheme()
    func toolbarDidTapSettings()
    func toolbarDidTapQuickPaste(_ text: String)
}

final class TopToolbarView: UIView {
    weak var delegate: TopToolbarDelegate?

    private let actionsContainer = UIStackView()
    private let suggestionsContainer = UIStackView()
    private let toggleToolbarButton = UIButton(type: .system)
    private let dividerLine = UIView()

    // Zhuyin scrollable candidate strip + phonetic preview + expand button
    private let zhuyinContainer = UIView()
    private let phoneticBadge = UILabel()
    private let zhuyinScrollView = UIScrollView()
    private let zhuyinStackView = UIStackView()
    private let expandDrawerButton = UIButton(type: .system)

    private let emojiButton = UIButton(type: .system)
    private let clipboardButton = UIButton(type: .system)
    private let oneHandButton = UIButton(type: .system)
    private let themeButton = UIButton(type: .system)
    private let settingsButton = UIButton(type: .system)
    private let quickPasteButton = UIButton(type: .system)

    private var suggestionButtons: [UIButton] = []
    private var currentSuggestions: [String] = []
    private var primaryHighlightIndex: Int?
    private var currentZhuyinCandidates: [String] = []
    private var quickPasteText: String?
    private var theme: KeyboardTheme = .lightBase
    private var isDrawerExpanded = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        dividerLine.translatesAutoresizingMaskIntoConstraints = false
        addSubview(dividerLine)

        actionsContainer.axis = .horizontal
        actionsContainer.distribution = .fillEqually
        actionsContainer.alignment = .fill
        actionsContainer.translatesAutoresizingMaskIntoConstraints = false
        addSubview(actionsContainer)

        let iconConfig = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        configureActionButton(emojiButton, image: UIImage(systemName: "face.smiling", withConfiguration: iconConfig), action: #selector(didTapEmoji))
        configureActionButton(clipboardButton, image: UIImage(systemName: "doc.on.clipboard", withConfiguration: iconConfig), action: #selector(didTapClipboard))
        configureActionButton(oneHandButton, image: UIImage(systemName: "hand.point.up.left", withConfiguration: iconConfig), action: #selector(didTapOneHanded))
        configureActionButton(themeButton, image: UIImage(systemName: "paintbrush", withConfiguration: iconConfig), action: #selector(didTapTheme))
        configureActionButton(settingsButton, image: UIImage(systemName: "gearshape", withConfiguration: iconConfig), action: #selector(didTapSettings))

        [emojiButton, clipboardButton, oneHandButton, themeButton, settingsButton].forEach {
            actionsContainer.addArrangedSubview($0)
        }

        quickPasteButton.translatesAutoresizingMaskIntoConstraints = false
        quickPasteButton.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        quickPasteButton.titleLabel?.lineBreakMode = .byTruncatingTail
        quickPasteButton.layer.cornerRadius = 14
        quickPasteButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
        quickPasteButton.addTarget(self, action: #selector(didTapQuickPaste), for: .touchUpInside)
        quickPasteButton.isHidden = true
        addSubview(quickPasteButton)

        toggleToolbarButton.translatesAutoresizingMaskIntoConstraints = false
        toggleToolbarButton.setImage(UIImage(systemName: "chevron.right", withConfiguration: iconConfig), for: .normal)
        toggleToolbarButton.addTarget(self, action: #selector(didTapToggleMode), for: .touchUpInside)
        toggleToolbarButton.isHidden = true
        addSubview(toggleToolbarButton)

        suggestionsContainer.axis = .horizontal
        suggestionsContainer.distribution = .fillEqually
        suggestionsContainer.alignment = .fill
        suggestionsContainer.spacing = 4
        suggestionsContainer.translatesAutoresizingMaskIntoConstraints = false
        suggestionsContainer.isHidden = true
        addSubview(suggestionsContainer)

        for i in 0..<3 {
            let btn = UIButton(type: .system)
            btn.tag = i
            btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .regular)
            btn.titleLabel?.lineBreakMode = .byTruncatingTail
            btn.layer.cornerRadius = 8
            btn.addTarget(self, action: #selector(didTapSuggestion(_:)), for: .touchUpInside)
            suggestionsContainer.addArrangedSubview(btn)
            suggestionButtons.append(btn)
        }

        // Zhuyin candidate strip
        zhuyinContainer.translatesAutoresizingMaskIntoConstraints = false
        zhuyinContainer.isHidden = true
        addSubview(zhuyinContainer)

        phoneticBadge.font = .systemFont(ofSize: 11.5, weight: .semibold)
        phoneticBadge.textAlignment = .center
        phoneticBadge.layer.cornerRadius = 6
        phoneticBadge.layer.masksToBounds = true
        phoneticBadge.translatesAutoresizingMaskIntoConstraints = false
        zhuyinContainer.addSubview(phoneticBadge)

        zhuyinScrollView.showsHorizontalScrollIndicator = false
        zhuyinScrollView.translatesAutoresizingMaskIntoConstraints = false
        zhuyinContainer.addSubview(zhuyinScrollView)

        zhuyinStackView.axis = .horizontal
        zhuyinStackView.spacing = 4
        zhuyinStackView.alignment = .center
        zhuyinStackView.translatesAutoresizingMaskIntoConstraints = false
        zhuyinScrollView.addSubview(zhuyinStackView)

        expandDrawerButton.translatesAutoresizingMaskIntoConstraints = false
        expandDrawerButton.setImage(UIImage(systemName: "chevron.down", withConfiguration: iconConfig), for: .normal)
        expandDrawerButton.addTarget(self, action: #selector(didTapExpandDrawer), for: .touchUpInside)
        zhuyinContainer.addSubview(expandDrawerButton)

        NSLayoutConstraint.activate([
            dividerLine.leadingAnchor.constraint(equalTo: leadingAnchor),
            dividerLine.trailingAnchor.constraint(equalTo: trailingAnchor),
            dividerLine.bottomAnchor.constraint(equalTo: bottomAnchor),
            dividerLine.heightAnchor.constraint(equalToConstant: 0.5),

            actionsContainer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            actionsContainer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            actionsContainer.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            actionsContainer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),

            toggleToolbarButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            toggleToolbarButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            toggleToolbarButton.widthAnchor.constraint(equalToConstant: 32),
            toggleToolbarButton.heightAnchor.constraint(equalToConstant: 32),

            suggestionsContainer.leadingAnchor.constraint(equalTo: toggleToolbarButton.trailingAnchor, constant: 2),
            suggestionsContainer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            suggestionsContainer.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            suggestionsContainer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),

            quickPasteButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            quickPasteButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            quickPasteButton.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.72),
            quickPasteButton.heightAnchor.constraint(equalToConstant: 28),

            zhuyinContainer.leadingAnchor.constraint(equalTo: toggleToolbarButton.trailingAnchor, constant: 2),
            zhuyinContainer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            zhuyinContainer.topAnchor.constraint(equalTo: topAnchor),
            zhuyinContainer.bottomAnchor.constraint(equalTo: bottomAnchor),

            phoneticBadge.leadingAnchor.constraint(equalTo: zhuyinContainer.leadingAnchor, constant: 2),
            phoneticBadge.centerYAnchor.constraint(equalTo: zhuyinContainer.centerYAnchor),
            phoneticBadge.heightAnchor.constraint(equalToConstant: 24),
            phoneticBadge.widthAnchor.constraint(lessThanOrEqualToConstant: 112),

            expandDrawerButton.trailingAnchor.constraint(equalTo: zhuyinContainer.trailingAnchor, constant: -2),
            expandDrawerButton.centerYAnchor.constraint(equalTo: zhuyinContainer.centerYAnchor),
            expandDrawerButton.widthAnchor.constraint(equalToConstant: 34),
            expandDrawerButton.heightAnchor.constraint(equalToConstant: 34),

            zhuyinScrollView.leadingAnchor.constraint(equalTo: phoneticBadge.trailingAnchor, constant: 4),
            zhuyinScrollView.trailingAnchor.constraint(equalTo: expandDrawerButton.leadingAnchor, constant: -2),
            zhuyinScrollView.topAnchor.constraint(equalTo: zhuyinContainer.topAnchor, constant: 3),
            zhuyinScrollView.bottomAnchor.constraint(equalTo: zhuyinContainer.bottomAnchor, constant: -3),

            zhuyinStackView.topAnchor.constraint(equalTo: zhuyinScrollView.topAnchor),
            zhuyinStackView.bottomAnchor.constraint(equalTo: zhuyinScrollView.bottomAnchor),
            zhuyinStackView.leadingAnchor.constraint(equalTo: zhuyinScrollView.leadingAnchor),
            zhuyinStackView.trailingAnchor.constraint(equalTo: zhuyinScrollView.trailingAnchor),
            zhuyinStackView.heightAnchor.constraint(equalTo: zhuyinScrollView.heightAnchor)
        ])
    }

    private func configureActionButton(_ button: UIButton, image: UIImage?, action: Selector) {
        button.setImage(image, for: .normal)
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    func applyTheme(_ theme: KeyboardTheme) {
        self.theme = theme
        backgroundColor = theme.toolbarBackground
        dividerLine.backgroundColor = theme.divider

        [emojiButton, clipboardButton, oneHandButton, themeButton, settingsButton, toggleToolbarButton, expandDrawerButton].forEach {
            $0.tintColor = theme.secondaryText
        }

        phoneticBadge.backgroundColor = theme.accentBackground.withAlphaComponent(0.18)
        phoneticBadge.textColor = theme.accentBackground

        quickPasteButton.backgroundColor = theme.keyBackground.withAlphaComponent(0.90)
        quickPasteButton.setTitleColor(theme.keyText, for: .normal)
        quickPasteButton.layer.borderColor = theme.divider.cgColor
        quickPasteButton.layer.borderWidth = 0.8

        for (i, btn) in suggestionButtons.enumerated() {
            let isPrimary = (primaryHighlightIndex == i) && !currentSuggestions.isEmpty
            btn.titleLabel?.font = isPrimary
                ? .systemFont(ofSize: 15.5, weight: .bold)
                : .systemFont(ofSize: 14.5, weight: .regular)
            btn.setTitleColor(isPrimary ? theme.keyText : theme.secondaryText, for: .normal)
            btn.backgroundColor = isPrimary ? theme.keyBackground.withAlphaComponent(theme.usesPhotoBackground ? 0.35 : 0.78) : .clear
        }

        refreshZhuyinButtonsStyle()
    }

    func updateSuggestions(_ suggestions: [String], primaryIndex: Int? = nil) {
        currentSuggestions = suggestions
        primaryHighlightIndex = primaryIndex
        currentZhuyinCandidates = []
        zhuyinContainer.isHidden = true

        if suggestions.isEmpty {
            showActionsMode()
        } else {
            quickPasteText = nil
            quickPasteButton.isHidden = true
            actionsContainer.isHidden = true
            toggleToolbarButton.isHidden = false
            suggestionsContainer.isHidden = false

            for (i, btn) in suggestionButtons.enumerated() {
                if i < suggestions.count {
                    btn.setTitle(suggestions[i], for: .normal)
                    btn.isHidden = false
                } else {
                    btn.setTitle(nil, for: .normal)
                    btn.isHidden = true
                }
            }
            applyTheme(theme)
        }
    }

    func updateZhuyinCandidates(_ candidates: [String], phoneticText: String, drawerExpanded: Bool) {
        currentZhuyinCandidates = candidates
        currentSuggestions = []
        isDrawerExpanded = drawerExpanded

        let iconConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        expandDrawerButton.setImage(
            UIImage(systemName: drawerExpanded ? "chevron.up" : "chevron.down", withConfiguration: iconConfig),
            for: .normal
        )

        if candidates.isEmpty && phoneticText.isEmpty {
            zhuyinContainer.isHidden = true
            showActionsMode()
            return
        }

        quickPasteText = nil
        quickPasteButton.isHidden = true
        actionsContainer.isHidden = true
        suggestionsContainer.isHidden = true
        toggleToolbarButton.isHidden = false
        zhuyinContainer.isHidden = false

        if phoneticText.isEmpty {
            phoneticBadge.text = ""
            phoneticBadge.isHidden = true
        } else {
            phoneticBadge.text = " \(phoneticText) "
            phoneticBadge.isHidden = false
        }

        zhuyinStackView.arrangedSubviews.forEach {
            zhuyinStackView.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        for (i, text) in candidates.prefix(24).enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = i
            btn.setTitle(text, for: .normal)
            btn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
            btn.layer.cornerRadius = 8
            btn.addTarget(self, action: #selector(didTapZhuyinCandidate(_:)), for: .touchUpInside)
            zhuyinStackView.addArrangedSubview(btn)
        }

        zhuyinScrollView.setContentOffset(.zero, animated: false)
        refreshZhuyinButtonsStyle()
    }

    private func refreshZhuyinButtonsStyle() {
        for (i, sub) in zhuyinStackView.arrangedSubviews.enumerated() {
            guard let btn = sub as? UIButton else { continue }
            let isFirst = (i == 0 && !phoneticBadge.isHidden)
            btn.titleLabel?.font = isFirst
                ? .systemFont(ofSize: 16.5, weight: .bold)
                : .systemFont(ofSize: 16, weight: .regular)
            btn.setTitleColor(isFirst ? theme.keyText : theme.secondaryText, for: .normal)
            btn.backgroundColor = isFirst
                ? theme.keyBackground.withAlphaComponent(theme.usesPhotoBackground ? 0.38 : 0.85)
                : .clear
        }
    }

    func showQuickPasteChip(_ text: String?) {
        guard currentSuggestions.isEmpty && currentZhuyinCandidates.isEmpty else { return }
        if let text = text, !text.isEmpty {
            quickPasteText = text
            let compact = text.replacingOccurrences(of: "\n", with: " ")
            quickPasteButton.setTitle("📋 \(compact)", for: .normal)
            quickPasteButton.isHidden = false
            actionsContainer.isHidden = true
            toggleToolbarButton.isHidden = false
            suggestionsContainer.isHidden = true
            zhuyinContainer.isHidden = true
        } else {
            quickPasteText = nil
            showActionsMode()
        }
    }

    func setActivePanelHighlight(emoji: Bool = false, clipboard: Bool = false, settings: Bool = false) {
        emojiButton.tintColor = emoji ? theme.accentBackground : theme.secondaryText
        clipboardButton.tintColor = clipboard ? theme.accentBackground : theme.secondaryText
        settingsButton.tintColor = settings ? theme.accentBackground : theme.secondaryText
    }

    private func showActionsMode() {
        actionsContainer.isHidden = false
        suggestionsContainer.isHidden = true
        zhuyinContainer.isHidden = true
        toggleToolbarButton.isHidden = true
        quickPasteButton.isHidden = true
    }

    @objc private func didTapToggleMode() {
        quickPasteText = nil
        showActionsMode()
    }

    @objc private func didTapSuggestion(_ sender: UIButton) {
        guard sender.tag < currentSuggestions.count else { return }
        let raw = currentSuggestions[sender.tag]
        if raw.hasPrefix("\"") && raw.hasSuffix("\"") && raw.count >= 2 {
            let stripped = String(raw.dropFirst().dropLast())
            delegate?.toolbarDidSelectSuggestion(stripped, isVerbatim: true)
        } else {
            delegate?.toolbarDidSelectSuggestion(raw, isVerbatim: false)
        }
    }

    @objc private func didTapZhuyinCandidate(_ sender: UIButton) {
        delegate?.toolbarDidSelectZhuyinCandidate(at: sender.tag)
    }

    @objc private func didTapExpandDrawer() {
        delegate?.toolbarDidToggleZhuyinDrawer()
    }

    @objc private func didTapEmoji() { delegate?.toolbarDidTapEmoji() }
    @objc private func didTapClipboard() { delegate?.toolbarDidTapClipboard() }
    @objc private func didTapOneHanded() { delegate?.toolbarDidTapOneHanded() }
    @objc private func didTapTheme() { delegate?.toolbarDidTapCycleTheme() }
    @objc private func didTapSettings() { delegate?.toolbarDidTapSettings() }

    @objc private func didTapQuickPaste() {
        if let text = quickPasteText {
            quickPasteText = nil
            showActionsMode()
            delegate?.toolbarDidTapQuickPaste(text)
        }
    }
}
