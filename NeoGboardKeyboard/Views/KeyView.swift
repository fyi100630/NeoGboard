import UIKit

final class KeyView: UIView {
    let spec: KeySpec

    private let backgroundCard = UIView()
    private let titleLabel = UILabel()
    private let hintLabel = UILabel()
    private let iconView = UIImageView()

    private var theme: KeyboardTheme
    private var isPressed = false

    init(spec: KeySpec, theme: KeyboardTheme) {
        self.spec = spec
        self.theme = theme
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        setupUI()
        applyTheme(theme)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundCard.layer.cornerRadius = (spec.style == .regular || spec.style == .space) ? 7.0 : 9.0
        backgroundCard.layer.shadowOffset = CGSize(width: 0, height: 1.0)
        backgroundCard.layer.shadowRadius = 0.4
        backgroundCard.layer.shadowOpacity = 1.0
        addSubview(backgroundCard)

        titleLabel.textAlignment = .center
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.65
        if spec.style == .space {
            titleLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
            titleLabel.text = spec.label
        } else if case .zhuyin = spec.action {
            titleLabel.font = .systemFont(ofSize: 18.5, weight: .regular)
            titleLabel.text = spec.label
        } else if spec.label.count > 1 {
            titleLabel.font = .systemFont(ofSize: 14.0, weight: .medium)
            titleLabel.text = spec.label
        } else {
            titleLabel.font = .systemFont(ofSize: 21.5, weight: .regular)
            titleLabel.text = spec.label
        }
        backgroundCard.addSubview(titleLabel)

        if let hint = spec.secondaryHint, !hint.isEmpty {
            hintLabel.text = hint
            hintLabel.font = .systemFont(ofSize: 9.5, weight: .medium)
            hintLabel.textAlignment = .right
            backgroundCard.addSubview(hintLabel)
        }

        if let imgName = spec.systemImage {
            let config = UIImage.SymbolConfiguration(pointSize: 17.5, weight: .medium)
            iconView.image = UIImage(systemName: imgName, withConfiguration: config)
            iconView.contentMode = .scaleAspectFit
            backgroundCard.addSubview(iconView)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let isZhuyinKey: Bool
        if case .zhuyin = spec.action { isZhuyinKey = true } else { isZhuyinKey = false }
        let insetX: CGFloat = theme.showKeyBorders ? (isZhuyinKey ? 1.8 : 2.4) : 1.0
        let insetY: CGFloat = theme.showKeyBorders ? (isZhuyinKey ? 2.4 : 3.2) : 1.8
        backgroundCard.frame = bounds.insetBy(dx: insetX, dy: insetY)

        if spec.style == .accent {
            backgroundCard.layer.cornerRadius = min(backgroundCard.bounds.height * 0.44, 16)
        } else {
            backgroundCard.layer.cornerRadius = theme.showKeyBorders ? 7.0 : 10.0
        }

        backgroundCard.layer.shadowPath = theme.showKeyBorders
            ? UIBezierPath(roundedRect: backgroundCard.bounds, cornerRadius: backgroundCard.layer.cornerRadius).cgPath
            : nil

        let cardBounds = backgroundCard.bounds
        titleLabel.frame = cardBounds.insetBy(dx: 2, dy: 2)

        if hintLabel.superview != nil {
            hintLabel.frame = CGRect(x: cardBounds.width - 15, y: 2, width: 12, height: 11)
        }

        if iconView.superview != nil {
            let iconSize: CGFloat = min(22, cardBounds.height * 0.56)
            iconView.frame = CGRect(
                x: (cardBounds.width - iconSize) / 2,
                y: (cardBounds.height - iconSize) / 2,
                width: iconSize,
                height: iconSize
            )
        }
    }

    func setPressed(_ pressed: Bool) {
        guard isPressed != pressed else { return }
        isPressed = pressed
        updateColors()
    }

    func applyTheme(_ theme: KeyboardTheme) {
        self.theme = theme
        setNeedsLayout()
        updateColors()
    }

    private func updateColors() {
        let opacity = theme.keyOpacity
        let showBorders = theme.showKeyBorders

        switch spec.style {
        case .regular:
            if showBorders {
                backgroundCard.backgroundColor = (isPressed ? theme.keyHighlighted : theme.keyBackground).withAlphaComponent(opacity)
            } else {
                backgroundCard.backgroundColor = isPressed ? theme.keyHighlighted.withAlphaComponent(0.55) : .clear
            }
            titleLabel.textColor = theme.keyText
            iconView.tintColor = theme.keyText
        case .space:
            if showBorders {
                backgroundCard.backgroundColor = (isPressed ? theme.keyHighlighted : theme.keyBackground).withAlphaComponent(opacity)
            } else {
                // Subtle pill spacebar even in borderless mode, just like Android Gboard
                let baseAlpha: CGFloat = theme.usesPhotoBackground ? 0.24 : 0.32
                backgroundCard.backgroundColor = (isPressed ? theme.keyHighlighted : theme.specialKeyBackground).withAlphaComponent(baseAlpha)
            }
            titleLabel.textColor = theme.secondaryText
            iconView.tintColor = theme.secondaryText
        case .special:
            if showBorders {
                backgroundCard.backgroundColor = (isPressed ? theme.specialKeyHighlighted : theme.specialKeyBackground).withAlphaComponent(opacity)
            } else {
                backgroundCard.backgroundColor = isPressed ? theme.specialKeyHighlighted.withAlphaComponent(0.55) : .clear
            }
            titleLabel.textColor = theme.keyText
            iconView.tintColor = theme.keyText
        case .accent:
            backgroundCard.backgroundColor = (isPressed ? theme.accentHighlighted : theme.accentBackground).withAlphaComponent(max(opacity, 0.88))
            titleLabel.textColor = theme.accentText
            iconView.tintColor = theme.accentText
        }

        hintLabel.textColor = theme.secondaryText.withAlphaComponent(0.78)
        backgroundCard.layer.shadowColor = (showBorders && !theme.usesPhotoBackground) ? theme.keyShadow.cgColor : UIColor.clear.cgColor

        // Subtle text shadow for crisp legibility over custom photo backgrounds
        if theme.usesPhotoBackground {
            titleLabel.shadowColor = UIColor.black.withAlphaComponent(0.55)
            titleLabel.shadowOffset = CGSize(width: 0, height: 1)
        } else {
            titleLabel.shadowColor = nil
            titleLabel.shadowOffset = .zero
        }
    }
}

final class KeyPopupBubbleView: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        layer.cornerRadius = 10
        layer.borderWidth = 0.5
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 3)
        layer.shadowRadius = 6
        layer.shadowOpacity = 0.24

        label.textAlignment = .center
        label.font = .systemFont(ofSize: 28, weight: .medium)
        addSubview(label)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds
    }

    func configure(text: String, theme: KeyboardTheme, anchorFrame: CGRect, in containerBounds: CGRect) {
        label.text = text
        label.textColor = theme.keyText
        backgroundColor = theme.popupBackground
        layer.borderColor = theme.popupBorder.cgColor

        let popupW = max(anchorFrame.width + 14, 46)
        let popupH: CGFloat = 54
        var x = anchorFrame.midX - popupW / 2
        x = max(4, min(x, containerBounds.width - popupW - 4))
        let y = max(-10, anchorFrame.minY - popupH - 4)
        frame = CGRect(x: x, y: y, width: popupW, height: popupH)
    }
}

final class LongPressPickerView: UIView {
    private var options: [String] = []
    private var optionLabels: [UILabel] = []
    private(set) var selectedIndex: Int = 0
    private var theme: KeyboardTheme = .lightBase

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        layer.cornerRadius = 11
        layer.borderWidth = 0.5
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 4)
        layer.shadowRadius = 8
        layer.shadowOpacity = 0.28
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var selectedOption: String? {
        guard selectedIndex >= 0, selectedIndex < options.count else { return nil }
        return options[selectedIndex]
    }

    func configure(options: [String], theme: KeyboardTheme, anchorFrame: CGRect, in containerBounds: CGRect) {
        self.options = options
        self.theme = theme
        self.selectedIndex = 0

        optionLabels.forEach { $0.removeFromSuperview() }
        optionLabels.removeAll()

        backgroundColor = theme.popupBackground
        layer.borderColor = theme.popupBorder.cgColor

        let itemW: CGFloat = 38
        let itemH: CGFloat = 44
        let pad: CGFloat = 4
        let totalW = CGFloat(options.count) * itemW + pad * 2
        let totalH = itemH + pad * 2

        var x = anchorFrame.midX - totalW / 2
        x = max(6, min(x, containerBounds.width - totalW - 6))
        let y = max(-8, anchorFrame.minY - totalH - 6)
        frame = CGRect(x: x, y: y, width: totalW, height: totalH)

        for (i, opt) in options.enumerated() {
            let lbl = UILabel(frame: CGRect(x: pad + CGFloat(i) * itemW, y: pad, width: itemW, height: itemH))
            lbl.text = opt
            lbl.textAlignment = .center
            lbl.font = .systemFont(ofSize: 20, weight: .medium)
            lbl.layer.cornerRadius = 8
            lbl.layer.masksToBounds = true
            addSubview(lbl)
            optionLabels.append(lbl)
        }
        updateSelectionUI()
    }

    func updateSelection(at pointInContainer: CGPoint) {
        guard !options.isEmpty else { return }
        let localX = pointInContainer.x - frame.minX - 4
        let itemW = (frame.width - 8) / CGFloat(options.count)
        let idx = max(0, min(options.count - 1, Int(floor(localX / max(itemW, 1)))))
        if idx != selectedIndex {
            selectedIndex = idx
            updateSelectionUI()
        }
    }

    private func updateSelectionUI() {
        for (i, lbl) in optionLabels.enumerated() {
            if i == selectedIndex {
                lbl.backgroundColor = theme.accentBackground
                lbl.textColor = theme.accentText
            } else {
                lbl.backgroundColor = .clear
                lbl.textColor = theme.keyText
            }
        }
    }
}
