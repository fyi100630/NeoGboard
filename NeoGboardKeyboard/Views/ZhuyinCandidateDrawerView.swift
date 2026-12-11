import UIKit

protocol ZhuyinCandidateDrawerDelegate: AnyObject {
    func zhuyinDrawerDidSelectCandidate(at index: Int)
    func zhuyinDrawerDidRequestClose()
}

final class ZhuyinCandidateDrawerView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    weak var delegate: ZhuyinCandidateDrawerDelegate?

    private let collectionView: UICollectionView
    private var candidates: [String] = []
    private var theme: KeyboardTheme = .lightBase

    override init(frame: CGRect) {
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 6
        layout.minimumLineSpacing = 6
        layout.sectionInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(ZhuyinCandidateCell.self, forCellWithReuseIdentifier: ZhuyinCandidateCell.reuseID)
        addSubview(collectionView)

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func reload(candidates: [String], theme: KeyboardTheme) {
        self.candidates = candidates
        self.theme = theme
        backgroundColor = theme.usesPhotoBackground ? UIColor.black.withAlphaComponent(0.58) : theme.background
        collectionView.setContentOffset(.zero, animated: false)
        collectionView.reloadData()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        candidates.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ZhuyinCandidateCell.reuseID, for: indexPath) as? ZhuyinCandidateCell else {
            return UICollectionViewCell()
        }
        cell.configure(text: candidates[indexPath.item], isPrimary: indexPath.item == 0, theme: theme)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        delegate?.zhuyinDrawerDidSelectCandidate(at: indexPath.item)
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let text = candidates[indexPath.item]
        let width = max(50, CGFloat(text.count) * 22 + 24)
        return CGSize(width: min(width, collectionView.bounds.width - 16), height: 42)
    }
}

private final class ZhuyinCandidateCell: UICollectionViewCell {
    static let reuseID = "ZhuyinCandidateCell"
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.textAlignment = .center
        label.frame = contentView.bounds
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(label)
        contentView.layer.cornerRadius = 8
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(text: String, isPrimary: Bool, theme: KeyboardTheme) {
        label.text = text
        label.font = isPrimary ? .systemFont(ofSize: 18, weight: .bold) : .systemFont(ofSize: 18, weight: .regular)
        label.textColor = isPrimary ? theme.accentText : theme.keyText
        contentView.backgroundColor = isPrimary
            ? theme.accentBackground
            : theme.keyBackground.withAlphaComponent(theme.usesPhotoBackground ? 0.55 : 0.90)
    }
}
