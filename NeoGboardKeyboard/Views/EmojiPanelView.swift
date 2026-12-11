import UIKit

protocol EmojiPanelDelegate: AnyObject {
    func emojiPanelDidSelect(_ text: String)
    func emojiPanelDidTapBackspace()
    func emojiPanelDidRequestClose()
}

final class EmojiPanelView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    weak var delegate: EmojiPanelDelegate?

    private let categoryBar = UIStackView()
    private let collectionView: UICollectionView
    private let bottomBar = UIView()
    private let abcButton = UIButton(type: .system)
    private let backspaceButton = UIButton(type: .system)

    private var categoryButtons: [UIButton] = []
    private var selectedCategoryIndex = 0
    private var theme: KeyboardTheme = .lightBase

    private struct EmojiCategory {
        let icon: String
        let isKaomoji: Bool
        let items: [String]
    }

    private let categories: [EmojiCategory] = [
        EmojiCategory(icon: "😀", isKaomoji: false, items: [
            "😀", "😃", "😄", "😁", "😆", "😅", "🤣", "😂", "🙂", "🙃", "😉", "😊",
            "😇", "🥰", "😍", "🤩", "😘", "😗", "😋", "😛", "😜", "🤪", "😝", "🤗",
            "🤭", "🤫", "🤔", "🫡", "🤐", "🤨", "😐", "😑", "😶", "😏", "😒", "🙄",
            "😬", "😮‍💨", "😌", "😔", "😪", "🤤", "😴", "😷", "🤒", "🤕", "🤢", "🤮",
            "🥵", "🥶", "🥴", "😵", "🤯", "🤠", "🥳", "🥸", "😎", "🤓", "🧐", "😕",
            "😟", "🙁", "😮", "😯", "😲", "😳", "🥺", "🥹", "😦", "😨", "😰", "😥",
            "😢", "😭", "😱", "😖", "😣", "😞", "😓", "😩", "😫", "🥱", "😤", "😡",
            "😠", "🤬", "😈", "💀", "💩", "🤡", "👻", "👽", "🤖", "🫶", "🔥", "✨"
        ]),
        EmojiCategory(icon: "👍", isKaomoji: false, items: [
            "👋", "🤚", "🖐️", "✋", "👌", "🤌", "🤏", "✌️", "🤞", "🫰", "🤟", "🤘",
            "🤙", "👈", "👉", "👆", "👇", "☝️", "👍", "👎", "✊", "👊", "🤛", "🤜",
            "👏", "🙌", "🫶", "👐", "🤲", "🤝", "🙏", "✍️", "💅", "💪", "👀", "🧠"
        ]),
        EmojiCategory(icon: "❤️", isKaomoji: false, items: [
            "❤️", "🧡", "💛", "💚", "💙", "💜", "🖤", "🤍", "🤎", "💔", "❤️‍🔥", "💕",
            "💞", "💓", "💗", "💖", "💘", "💝", "⭐", "🌟", "💫", "✨", "⚡", "🔥",
            "💥", "🎉", "🎊", "🎈", "🎁", "🏆", "🎯", "💡", "📌", "✅", "❌", "⚠️"
        ]),
        EmojiCategory(icon: "🍜", isKaomoji: false, items: [
            "☕", "🍵", "🧋", "🍺", "🍻", "🥂", "🍷", "🥤", "🍕", "🍔", "🍟", "🌭",
            "🥪", "🌮", "🌯", "🍜", "🍝", "🍣", "🍤", "🍱", "🥟", "🍙", "🍚", "🍛",
            "🍰", "🎂", "🧁", "🍩", "🍪", "🍫", "🍦", "🍉", "🍓", "🍑", "🍎", "🍋"
        ]),
        EmojiCategory(icon: "顏文字", isKaomoji: true, items: [
            "(｡•̀ᴗ-)✧", "(´･ω･`)", "¯\\_(ツ)_/¯", "(╯°□°）╯︵ ┻━┻",
            "┬─┬ノ( º _ ºノ)", "ʕ•ᴥ•ʔ", "(ﾉ◕ヮ◕)ﾉ*:･ﾟ✧", "(づ｡◕‿‿◕｡)づ",
            "(╥﹏╥)", "(ง •̀_•́)ง", "(•_•)", "( ͡° ͜ʖ ͡°)",
            "ヾ(≧▽≦*)o", "(๑•̀ㅂ•́)و✧", "(｡ŏ﹏ŏ)", "o((>ω< ))o",
            "(*^▽^*)", "( ﾟдﾟ)", "(ಥ﹏ಥ)", "m(_ _)m"
        ])
    ]

    override init(frame: CGRect) {
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 4
        layout.minimumLineSpacing = 4
        layout.sectionInset = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        categoryBar.axis = .horizontal
        categoryBar.distribution = .fillEqually
        categoryBar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(categoryBar)

        for (i, cat) in categories.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = i
            btn.setTitle(cat.icon, for: .normal)
            btn.titleLabel?.font = cat.isKaomoji ? .systemFont(ofSize: 12, weight: .semibold) : .systemFont(ofSize: 18)
            btn.addTarget(self, action: #selector(didTapCategory(_:)), for: .touchUpInside)
            categoryBar.addArrangedSubview(btn)
            categoryButtons.append(btn)
        }

        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.reuseID)
        addSubview(collectionView)

        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bottomBar)

        abcButton.setTitle("ABC", for: .normal)
        abcButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        abcButton.layer.cornerRadius = 7
        abcButton.translatesAutoresizingMaskIntoConstraints = false
        abcButton.addTarget(self, action: #selector(didTapClose), for: .touchUpInside)
        bottomBar.addSubview(abcButton)

        let cfg = UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)
        backspaceButton.setImage(UIImage(systemName: "delete.left", withConfiguration: cfg), for: .normal)
        backspaceButton.layer.cornerRadius = 7
        backspaceButton.translatesAutoresizingMaskIntoConstraints = false
        backspaceButton.addTarget(self, action: #selector(didTapBackspace), for: .touchUpInside)
        bottomBar.addSubview(backspaceButton)

        NSLayoutConstraint.activate([
            categoryBar.topAnchor.constraint(equalTo: topAnchor),
            categoryBar.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            categoryBar.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            categoryBar.heightAnchor.constraint(equalToConstant: 34),

            bottomBar.bottomAnchor.constraint(equalTo: bottomAnchor),
            bottomBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottomBar.heightAnchor.constraint(equalToConstant: 42),

            abcButton.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 8),
            abcButton.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
            abcButton.widthAnchor.constraint(equalToConstant: 64),
            abcButton.heightAnchor.constraint(equalToConstant: 32),

            backspaceButton.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -8),
            backspaceButton.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
            backspaceButton.widthAnchor.constraint(equalToConstant: 56),
            backspaceButton.heightAnchor.constraint(equalToConstant: 32),

            collectionView.topAnchor.constraint(equalTo: categoryBar.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor)
        ])
    }

    func applyTheme(_ theme: KeyboardTheme) {
        self.theme = theme
        backgroundColor = theme.usesPhotoBackground ? UIColor.black.withAlphaComponent(0.35) : theme.background
        bottomBar.backgroundColor = theme.toolbarBackground
        abcButton.backgroundColor = theme.specialKeyBackground
        abcButton.setTitleColor(theme.keyText, for: .normal)
        backspaceButton.backgroundColor = theme.specialKeyBackground
        backspaceButton.tintColor = theme.keyText
        updateCategoryHighlights()
        collectionView.reloadData()
    }

    private func updateCategoryHighlights() {
        for (i, btn) in categoryButtons.enumerated() {
            btn.backgroundColor = (i == selectedCategoryIndex) ? theme.accentBackground.withAlphaComponent(0.22) : .clear
            btn.layer.cornerRadius = 6
            btn.setTitleColor(i == selectedCategoryIndex ? theme.accentBackground : theme.secondaryText, for: .normal)
        }
    }

    @objc private func didTapCategory(_ sender: UIButton) {
        selectedCategoryIndex = sender.tag
        updateCategoryHighlights()
        collectionView.setContentOffset(.zero, animated: false)
        collectionView.reloadData()
    }

    @objc private func didTapClose() { delegate?.emojiPanelDidRequestClose() }
    @objc private func didTapBackspace() { delegate?.emojiPanelDidTapBackspace() }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        categories[selectedCategoryIndex].items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiCell.reuseID, for: indexPath) as? EmojiCell else {
            return UICollectionViewCell()
        }
        let cat = categories[selectedCategoryIndex]
        cell.configure(text: cat.items[indexPath.item], isKaomoji: cat.isKaomoji, theme: theme)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let item = categories[selectedCategoryIndex].items[indexPath.item]
        delegate?.emojiPanelDidSelect(item)
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let cat = categories[selectedCategoryIndex]
        if cat.isKaomoji {
            let w = (collectionView.bounds.width - 28) / 2
            return CGSize(width: max(120, w), height: 38)
        } else {
            let w = (collectionView.bounds.width - 44) / 8
            return CGSize(width: max(34, w), height: 38)
        }
    }
}

private final class EmojiCell: UICollectionViewCell {
    static let reuseID = "EmojiCell"
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.65
        label.frame = contentView.bounds
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(label)
        contentView.layer.cornerRadius = 7
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(text: String, isKaomoji: Bool, theme: KeyboardTheme) {
        label.text = text
        label.font = isKaomoji ? .systemFont(ofSize: 13.5, weight: .medium) : .systemFont(ofSize: 24)
        label.textColor = theme.keyText
        contentView.backgroundColor = isKaomoji ? theme.keyBackground.withAlphaComponent(0.65) : .clear
    }
}
