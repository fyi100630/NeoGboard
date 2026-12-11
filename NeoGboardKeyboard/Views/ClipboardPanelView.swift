import UIKit

protocol ClipboardPanelDelegate: AnyObject {
    func clipboardPanelDidSelectText(_ text: String)
    func clipboardPanelDidRequestClose()
}

final class ClipboardPanelView: UIView, UITableViewDataSource, UITableViewDelegate {
    weak var delegate: ClipboardPanelDelegate?

    private let headerView = UIView()
    private let titleLabel = UILabel()
    private let clearButton = UIButton(type: .system)
    private let closeButton = UIButton(type: .system)
    private let noticeLabel = UILabel()
    private let tableView = UITableView(frame: .zero, style: .plain)

    private var theme: KeyboardTheme = .lightBase
    private var hasFullAccess: Bool = false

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

        titleLabel.text = "剪貼簿歷史"
        titleLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(titleLabel)

        clearButton.setTitle("清除", for: .normal)
        clearButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        clearButton.translatesAutoresizingMaskIntoConstraints = false
        clearButton.addTarget(self, action: #selector(didTapClear), for: .touchUpInside)
        headerView.addSubview(clearButton)

        closeButton.setTitle("完成", for: .normal)
        closeButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.addTarget(self, action: #selector(didTapClose), for: .touchUpInside)
        headerView.addSubview(closeButton)

        noticeLabel.font = .systemFont(ofSize: 12)
        noticeLabel.numberOfLines = 0
        noticeLabel.textAlignment = .center
        noticeLabel.translatesAutoresizingMaskIntoConstraints = false
        noticeLabel.isHidden = true
        addSubview(noticeLabel)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = .clear
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        tableView.register(ClipboardCell.self, forCellReuseIdentifier: ClipboardCell.reuseID)
        addSubview(tableView)

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: topAnchor),
            headerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            headerView.heightAnchor.constraint(equalToConstant: 36),

            titleLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 12),
            titleLabel.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),

            closeButton.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -12),
            closeButton.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),

            clearButton.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -14),
            clearButton.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),

            noticeLabel.topAnchor.constraint(equalTo: headerView.bottomAnchor, constant: 16),
            noticeLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            noticeLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),

            tableView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func reload(hasFullAccess: Bool, theme: KeyboardTheme) {
        self.hasFullAccess = hasFullAccess
        self.theme = theme

        backgroundColor = theme.usesPhotoBackground ? UIColor.black.withAlphaComponent(0.55) : theme.background
        headerView.backgroundColor = theme.toolbarBackground
        titleLabel.textColor = theme.keyText
        clearButton.setTitleColor(theme.secondaryText, for: .normal)
        closeButton.setTitleColor(theme.accentBackground, for: .normal)
        noticeLabel.textColor = theme.secondaryText
        tableView.separatorColor = theme.divider

        ClipboardStore.shared.captureSystemClipboardIfNeeded(hasFullAccess: hasFullAccess)

        let items = ClipboardStore.shared.items
        if !hasFullAccess && items.isEmpty {
            noticeLabel.text = "請前往 iOS 設定 > 一般 > 鍵盤 > NeoGboard\n開啟「允許完整取用」以自動記錄剪貼簿內容。"
            noticeLabel.isHidden = false
            tableView.isHidden = true
        } else if items.isEmpty {
            noticeLabel.text = "目前還沒有剪貼簿紀錄。\n在其他地方複製文字後，這裡會自動顯示。"
            noticeLabel.isHidden = false
            tableView.isHidden = true
        } else {
            noticeLabel.isHidden = true
            tableView.isHidden = false
            tableView.reloadData()
        }
    }

    @objc private func didTapClear() {
        ClipboardStore.shared.clearUnpinned()
        reload(hasFullAccess: hasFullAccess, theme: theme)
    }

    @objc private func didTapClose() {
        delegate?.clipboardPanelDidRequestClose()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        ClipboardStore.shared.items.count
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        48
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: ClipboardCell.reuseID, for: indexPath) as? ClipboardCell else {
            return UITableViewCell()
        }
        let item = ClipboardStore.shared.items[indexPath.row]
        cell.configure(item: item, theme: theme)
        cell.onPin = { [weak self] in
            guard let self = self else { return }
            ClipboardStore.shared.togglePin(id: item.id)
            self.reload(hasFullAccess: self.hasFullAccess, theme: self.theme)
        }
        cell.onDelete = { [weak self] in
            guard let self = self else { return }
            ClipboardStore.shared.delete(id: item.id)
            self.reload(hasFullAccess: self.hasFullAccess, theme: self.theme)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = ClipboardStore.shared.items[indexPath.row]
        delegate?.clipboardPanelDidSelectText(item.text)
    }
}

private final class ClipboardCell: UITableViewCell {
    static let reuseID = "ClipboardCell"

    private let snippetLabel = UILabel()
    private let pinButton = UIButton(type: .system)
    private let deleteButton = UIButton(type: .system)

    var onPin: (() -> Void)?
    var onDelete: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        snippetLabel.font = .systemFont(ofSize: 14)
        snippetLabel.numberOfLines = 2
        snippetLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(snippetLabel)

        let cfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        pinButton.setImage(UIImage(systemName: "pin", withConfiguration: cfg), for: .normal)
        pinButton.translatesAutoresizingMaskIntoConstraints = false
        pinButton.addTarget(self, action: #selector(handlePin), for: .touchUpInside)
        contentView.addSubview(pinButton)

        deleteButton.setImage(UIImage(systemName: "trash", withConfiguration: cfg), for: .normal)
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        deleteButton.addTarget(self, action: #selector(handleDelete), for: .touchUpInside)
        contentView.addSubview(deleteButton)

        NSLayoutConstraint.activate([
            deleteButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -10),
            deleteButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            deleteButton.widthAnchor.constraint(equalToConstant: 32),
            deleteButton.heightAnchor.constraint(equalToConstant: 32),

            pinButton.trailingAnchor.constraint(equalTo: deleteButton.leadingAnchor, constant: -4),
            pinButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            pinButton.widthAnchor.constraint(equalToConstant: 32),
            pinButton.heightAnchor.constraint(equalToConstant: 32),

            snippetLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            snippetLabel.trailingAnchor.constraint(equalTo: pinButton.leadingAnchor, constant: -8),
            snippetLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(item: ClipboardItem, theme: KeyboardTheme) {
        snippetLabel.text = item.text.replacingOccurrences(of: "\n", with: " ↵ ")
        snippetLabel.textColor = theme.keyText
        let cfg = UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        pinButton.setImage(UIImage(systemName: item.isPinned ? "pin.fill" : "pin", withConfiguration: cfg), for: .normal)
        pinButton.tintColor = item.isPinned ? theme.accentBackground : theme.secondaryText
        deleteButton.tintColor = theme.secondaryText
    }

    @objc private func handlePin() { onPin?() }
    @objc private func handleDelete() { onDelete?() }
}
