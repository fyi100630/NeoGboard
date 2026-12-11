import UIKit

protocol SettingsPanelDelegate: AnyObject {
    func settingsPanelDidRequestClose()
    func settingsPanelHasFullAccess() -> Bool
}

final class SettingsPanelView: UIView {
    weak var delegate: SettingsPanelDelegate?

    private let headerView = UIView()
    private let titleLabel = UILabel()
    private let doneButton = UIButton(type: .system)
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private let statusLabel = UILabel()

    private var theme: KeyboardTheme = .lightBase

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        headerView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(headerView)

        titleLabel.text = "鍵盤與主題設定（免 App Groups）"
        titleLabel.font = .systemFont(ofSize: 13.5, weight: .semibold)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(titleLabel)

        doneButton.setTitle("完成", for: .normal)
        doneButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        doneButton.translatesAutoresizingMaskIntoConstraints = false
        doneButton.addTarget(self, action: #selector(didTapDone), for: .touchUpInside)
        headerView.addSubview(doneButton)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)

        stackView.axis = .vertical
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        statusLabel.font = .systemFont(ofSize: 12, weight: .medium)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 2
        statusLabel.isHidden = true

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: topAnchor),
            headerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            headerView.heightAnchor.constraint(equalToConstant: 36),

            titleLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 12),
            titleLabel.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),

            doneButton.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -12),
            doneButton.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),

            scrollView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            stackView.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 10),
            stackView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -12),
            stackView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -16),
            stackView.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -24)
        ])
    }

    func reload(theme: KeyboardTheme) {
        self.theme = theme
        backgroundColor = theme.usesPhotoBackground ? UIColor.black.withAlphaComponent(0.68) : theme.background
        headerView.backgroundColor = theme.toolbarBackground
        titleLabel.textColor = theme.keyText
        doneButton.setTitleColor(theme.accentBackground, for: .normal)
        statusLabel.textColor = theme.accentBackground

        stackView.arrangedSubviews.forEach {
            stackView.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let cfg = KeyboardSettings.shared.data

        // 0. Language Manager (Add / Remove Languages right inside NeoGboard!)
        stackView.addArrangedSubview(makeSectionHeader("語言管理（新增／停用語言，左下角按鍵切換）"))
        for lang in InputLanguage.allCases {
            let enabled = cfg.enabledLanguages.contains(lang)
            stackView.addArrangedSubview(makeToggleRow(title: lang.displayName, isOn: enabled) { val in
                var d = KeyboardSettings.shared.data
                if val {
                    if !d.enabledLanguages.contains(lang) {
                        d.enabledLanguages.append(lang)
                    }
                } else {
                    if d.enabledLanguages.count <= 1 {
                        return
                    }
                    d.enabledLanguages.removeAll { $0 == lang }
                    if d.inputLanguage == lang, let first = d.enabledLanguages.first {
                        d.inputLanguage = first
                    }
                }
                KeyboardSettings.shared.data = d
            })
        }

        // 1. Theme Presets (Horizontal Scrollable Pills)
        stackView.addArrangedSubview(makeSectionHeader("外觀主題（含滿版漸層 & 自訂圖片）"))
        stackView.addArrangedSubview(makeThemeCarousel(selected: cfg.theme))

        // 2. Custom Photo Background Controls
        stackView.addArrangedSubview(makePhotoBackgroundControls(cfg: cfg))

        // 3. Accent Color Swatches
        stackView.addArrangedSubview(makeSectionHeader("強調色（Enter / 滑行軌跡）"))
        stackView.addArrangedSubview(makeAccentSwatches(selectedIndex: cfg.accentColorIndex))

        // 4. Full-Bleed & Height Controls
        stackView.addArrangedSubview(makeSectionHeader("滿版鍵盤 & 尺寸"))
        stackView.addArrangedSubview(makeToggleRow(title: "按鍵邊框（關閉＝Android 滿版無框）", isOn: cfg.showKeyBorders) { val in
            var d = KeyboardSettings.shared.data
            d.showKeyBorders = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeToggleRow(title: "滿版零邊距（Edge-to-Edge）", isOn: cfg.fullBleedMode) { val in
            var d = KeyboardSettings.shared.data
            d.fullBleedMode = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeSegmentedRow(
            title: "鍵盤高度",
            items: KeyboardHeightPreset.allCases.map { $0.displayName },
            selectedIndex: KeyboardHeightPreset.allCases.firstIndex(of: cfg.heightPreset) ?? 1
        ) { idx in
            var d = KeyboardSettings.shared.data
            d.heightPreset = KeyboardHeightPreset.allCases[idx]
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeSegmentedRow(
            title: "單手模式",
            items: OneHandedMode.allCases.map { $0.displayName },
            selectedIndex: OneHandedMode.allCases.firstIndex(of: cfg.oneHandedMode) ?? 0
        ) { idx in
            var d = KeyboardSettings.shared.data
            d.oneHandedMode = OneHandedMode.allCases[idx]
            KeyboardSettings.shared.data = d
        })

        // 5. Android Auto-Correct & Typing Logic
        stackView.addArrangedSubview(makeSectionHeader("Android 風格中英文打錯修正與輸入邏輯"))
        stackView.addArrangedSubview(makeToggleRow(title: "中英文打錯自動修正（注音鄰鍵/模糊音/聲調）", isOn: cfg.autoCorrectEnabled) { val in
            var d = KeyboardSettings.shared.data
            d.autoCorrectEnabled = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeToggleRow(title: "下一詞預測（Bigram 智慧接詞）", isOn: cfg.nextWordPrediction) { val in
            var d = KeyboardSettings.shared.data
            d.nextWordPrediction = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeToggleRow(title: "雙擊空白鍵插入句號 (. )", isOn: cfg.doubleSpacePeriod) { val in
            var d = KeyboardSettings.shared.data
            d.doubleSpacePeriod = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeToggleRow(title: "句首自動大寫", isOn: cfg.autoCapitalize) { val in
            var d = KeyboardSettings.shared.data
            d.autoCapitalize = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeToggleRow(title: "滑行輸入（Glide Typing）", isOn: cfg.glideTypingEnabled) { val in
            var d = KeyboardSettings.shared.data
            d.glideTypingEnabled = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeToggleRow(title: "頂部獨立數字列 (1-0)", isOn: cfg.showNumberRow) { val in
            var d = KeyboardSettings.shared.data
            d.showNumberRow = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeToggleRow(title: "空白鍵左右滑動游標", isOn: cfg.spacebarCursorControl) { val in
            var d = KeyboardSettings.shared.data
            d.spacebarCursorControl = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeToggleRow(title: "按鍵氣泡放大預覽", isOn: cfg.keyPopupPreview) { val in
            var d = KeyboardSettings.shared.data
            d.keyPopupPreview = val
            KeyboardSettings.shared.data = d
        })
        stackView.addArrangedSubview(makeToggleRow(title: "觸覺震動回饋（需完整取用）", isOn: cfg.hapticFeedback) { val in
            var d = KeyboardSettings.shared.data
            d.hapticFeedback = val
            KeyboardSettings.shared.data = d
        })

        // 6. Backup / Restore via Clipboard
        stackView.addArrangedSubview(makeSectionHeader("設定備份（重簽不遺失）"))
        stackView.addArrangedSubview(makeBackupRow())
        stackView.addArrangedSubview(statusLabel)
    }

    private func makeSectionHeader(_ text: String) -> UILabel {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = .systemFont(ofSize: 12, weight: .bold)
        lbl.textColor = theme.secondaryText
        return lbl
    }

    private func makeThemeCarousel(selected: KeyboardThemeID) -> UIScrollView {
        let scroller = UIScrollView()
        scroller.showsHorizontalScrollIndicator = false
        scroller.heightAnchor.constraint(equalToConstant: 36).isActive = true

        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false
        scroller.addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: scroller.topAnchor),
            row.bottomAnchor.constraint(equalTo: scroller.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: scroller.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: scroller.trailingAnchor),
            row.heightAnchor.constraint(equalTo: scroller.heightAnchor)
        ])

        for id in KeyboardThemeID.allCases {
            let btn = ClosureButton(type: .system)
            btn.setTitle(id.displayName, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: id == selected ? .bold : .medium)
            btn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
            btn.layer.cornerRadius = 15
            if id == selected {
                btn.backgroundColor = theme.accentBackground
                btn.setTitleColor(theme.accentText, for: .normal)
            } else {
                btn.backgroundColor = theme.keyBackground.withAlphaComponent(0.75)
                btn.setTitleColor(theme.keyText, for: .normal)
            }
            btn.onTap = { [weak self] in
                if id == .customPhoto && !KeyboardSettings.shared.hasCustomBackgroundImage {
                    self?.showStatus("尚未設定自訂底圖，請先複製照片後點「從剪貼簿套用底圖」")
                    return
                }
                var d = KeyboardSettings.shared.data
                d.theme = id
                KeyboardSettings.shared.data = d
            }
            row.addArrangedSubview(btn)
        }
        return scroller
    }

    private func makePhotoBackgroundControls(cfg: KeyboardSettingsData) -> UIView {
        let box = UIStackView()
        box.axis = .vertical
        box.spacing = 8
        box.isLayoutMarginsRelativeArrangement = true
        box.layoutMargins = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        box.backgroundColor = theme.keyBackground.withAlphaComponent(0.45)
        box.layer.cornerRadius = 10

        let btnRow = UIStackView()
        btnRow.axis = .horizontal
        btnRow.spacing = 8
        btnRow.distribution = .fillEqually

        let applyPhotoBtn = ClosureButton(type: .system)
        applyPhotoBtn.setTitle("從剪貼簿套用底圖", for: .normal)
        applyPhotoBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        applyPhotoBtn.backgroundColor = theme.accentBackground
        applyPhotoBtn.setTitleColor(theme.accentText, for: .normal)
        applyPhotoBtn.layer.cornerRadius = 8
        applyPhotoBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true
        applyPhotoBtn.onTap = { [weak self] in
            self?.applyBackgroundFromClipboard()
        }

        let clearPhotoBtn = ClosureButton(type: .system)
        clearPhotoBtn.setTitle("移除底圖", for: .normal)
        clearPhotoBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        clearPhotoBtn.backgroundColor = theme.specialKeyBackground
        clearPhotoBtn.setTitleColor(theme.keyText, for: .normal)
        clearPhotoBtn.layer.cornerRadius = 8
        clearPhotoBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true
        clearPhotoBtn.onTap = { [weak self] in
            KeyboardSettings.shared.clearCustomBackgroundImage()
            self?.showStatus("已移除自訂背景圖")
        }

        btnRow.addArrangedSubview(applyPhotoBtn)
        btnRow.addArrangedSubview(clearPhotoBtn)
        // Keep status message visible if recently triggered
        if let photo = KeyboardSettings.shared.loadCustomBackgroundImage() {
            let preview = UIImageView(image: photo)
            preview.contentMode = .scaleAspectFill
            preview.clipsToBounds = true
            preview.layer.cornerRadius = 8
            preview.heightAnchor.constraint(equalToConstant: 64).isActive = true
            box.addArrangedSubview(preview)
        }

        box.addArrangedSubview(btnRow)

        box.addArrangedSubview(makeSliderRow(
            title: "底圖暗化",
            value: Float(cfg.backgroundDim),
            min: 0.0,
            max: 0.85
        ) { val in
            var d = KeyboardSettings.shared.data
            d.backgroundDim = Double(val)
            KeyboardSettings.shared.data = d
        })

        box.addArrangedSubview(makeSliderRow(
            title: "按鍵不透明度",
            value: Float(cfg.keyOpacity),
            min: 0.15,
            max: 1.0
        ) { val in
            var d = KeyboardSettings.shared.data
            d.keyOpacity = Double(val)
            KeyboardSettings.shared.data = d
        })

        return box
    }

    private func makeAccentSwatches(selectedIndex: Int) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 10
        row.alignment = .center
        row.distribution = .equalSpacing

        for (i, preset) in KeyboardTheme.accentPresets.enumerated() {
            let btn = ClosureButton(type: .custom)
            btn.backgroundColor = preset.color
            btn.layer.cornerRadius = 14
            btn.layer.borderWidth = (i == selectedIndex) ? 3.0 : 1.0
            btn.layer.borderColor = (i == selectedIndex) ? theme.keyText.cgColor : theme.divider.cgColor
            btn.widthAnchor.constraint(equalToConstant: 28).isActive = true
            btn.heightAnchor.constraint(equalToConstant: 28).isActive = true
            btn.onTap = {
                var d = KeyboardSettings.shared.data
                d.accentColorIndex = i
                KeyboardSettings.shared.data = d
            }
            row.addArrangedSubview(btn)
        }
        return row
    }

    private func makeSliderRow(title: String, value: Float, min: Float, max: Float, onChange: @escaping (Float) -> Void) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center

        let lbl = UILabel()
        lbl.text = title
        lbl.font = .systemFont(ofSize: 12.5)
        lbl.textColor = theme.keyText
        lbl.widthAnchor.constraint(equalToConstant: 82).isActive = true

        let slider = ClosureSlider()
        slider.minimumValue = min
        slider.maximumValue = max
        slider.value = value
        slider.minimumTrackTintColor = theme.accentBackground
        slider.onValueChanged = onChange

        row.addArrangedSubview(lbl)
        row.addArrangedSubview(slider)
        return row
    }

    private func makeToggleRow(title: String, isOn: Bool, onChange: @escaping (Bool) -> Void) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8

        let lbl = UILabel()
        lbl.text = title
        lbl.font = .systemFont(ofSize: 13.5)
        lbl.textColor = theme.keyText
        lbl.numberOfLines = 1
        lbl.adjustsFontSizeToFitWidth = true
        lbl.minimumScaleFactor = 0.8

        let toggle = ClosureSwitch()
        toggle.isOn = isOn
        toggle.onTintColor = theme.accentBackground
        toggle.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
        toggle.onValueChanged = onChange

        row.addArrangedSubview(lbl)
        row.addArrangedSubview(toggle)
        return row
    }

    private func makeSegmentedRow(title: String, items: [String], selectedIndex: Int, onChange: @escaping (Int) -> Void) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8

        let lbl = UILabel()
        lbl.text = title
        lbl.font = .systemFont(ofSize: 13.5)
        lbl.textColor = theme.keyText
        lbl.setContentHuggingPriority(.required, for: .horizontal)

        let seg = ClosureSegmentedControl(items: items)
        seg.selectedSegmentIndex = selectedIndex
        seg.onValueChanged = onChange

        row.addArrangedSubview(lbl)
        row.addArrangedSubview(seg)
        return row
    }

    private func makeBackupRow() -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 8
        row.distribution = .fillEqually

        let exportBtn = ClosureButton(type: .system)
        exportBtn.setTitle("匯出 JSON", for: .normal)
        exportBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        exportBtn.backgroundColor = theme.specialKeyBackground
        exportBtn.setTitleColor(theme.keyText, for: .normal)
        exportBtn.layer.cornerRadius = 8
        exportBtn.heightAnchor.constraint(equalToConstant: 34).isActive = true
        exportBtn.onTap = { [weak self] in
            guard self?.delegate?.settingsPanelHasFullAccess() == true else {
                self?.showStatus("請先在 iOS 設定開啟「允許完整取用」")
                return
            }
            if let json = KeyboardSettings.shared.exportJSON() {
                UIPasteboard.general.string = json
                self?.showStatus("已複製設定 JSON 到剪貼簿！")
            }
        }

        let importBtn = ClosureButton(type: .system)
        importBtn.setTitle("匯入 JSON", for: .normal)
        importBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        importBtn.backgroundColor = theme.specialKeyBackground
        importBtn.setTitleColor(theme.keyText, for: .normal)
        importBtn.layer.cornerRadius = 8
        importBtn.heightAnchor.constraint(equalToConstant: 34).isActive = true
        importBtn.onTap = { [weak self] in
            guard self?.delegate?.settingsPanelHasFullAccess() == true else {
                self?.showStatus("請先在 iOS 設定開啟「允許完整取用」")
                return
            }
            if let text = UIPasteboard.general.string, KeyboardSettings.shared.importJSON(text) {
                self?.showStatus("已成功從剪貼簿還原設定！")
            } else {
                self?.showStatus("剪貼簿中沒有有效的設定 JSON")
            }
        }

        row.addArrangedSubview(exportBtn)
        row.addArrangedSubview(importBtn)
        return row
    }

    private func applyBackgroundFromClipboard() {
        guard delegate?.settingsPanelHasFullAccess() == true else {
            showStatus("請先在 iOS 設定 > 鍵盤 > NeoGboard 開啟「允許完整取用」")
            return
        }
        switch KeyboardSettings.shared.importBackgroundFromPasteboard() {
        case .success:
            showStatus("已成功套用滿版自訂背景圖！（點右上「完成」即可看到完整效果）")
        case .failure(let err):
            showStatus(err.localizedDescription)
        }
    }

    private func showStatus(_ msg: String) {
        statusLabel.text = msg
        statusLabel.isHidden = false
    }

    @objc private func didTapDone() {
        delegate?.settingsPanelDidRequestClose()
    }
}

private final class ClosureSwitch: UISwitch {
    var onValueChanged: ((Bool) -> Void)?
    override init(frame: CGRect) {
        super.init(frame: frame)
        addTarget(self, action: #selector(changed), for: .valueChanged)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func changed() { onValueChanged?(isOn) }
}

private final class ClosureSegmentedControl: UISegmentedControl {
    var onValueChanged: ((Int) -> Void)?
    override init(items: [Any]?) {
        super.init(items: items)
        addTarget(self, action: #selector(changed), for: .valueChanged)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func changed() { onValueChanged?(selectedSegmentIndex) }
}

private final class ClosureSlider: UISlider {
    var onValueChanged: ((Float) -> Void)?
    override init(frame: CGRect) {
        super.init(frame: frame)
        isContinuous = false
        addTarget(self, action: #selector(changed), for: .valueChanged)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func changed() { onValueChanged?(value) }
}

private final class ClosureButton: UIButton {
    var onTap: (() -> Void)?
    override init(frame: CGRect) {
        super.init(frame: frame)
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func tapped() { onTap?() }
}
