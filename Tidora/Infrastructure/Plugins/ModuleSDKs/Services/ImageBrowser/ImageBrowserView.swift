//
//  ImageBrowserView.swift
//  Tidora
//
//  Fullscreen paging browser attached to the key window (mirrors YBImageBrowser).
//

import UIKit

final class ImageBrowserView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    var showReport = false {
        didSet { topBar.reportButton.isHidden = !showReport }
    }
    var onEvent: (([String: Any]) -> Void)?

    private(set) var currentPage: Int
    private let items: [ImageBrowserItem]
    private let layout = UICollectionViewFlowLayout()
    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
    private let topBar = ImageBrowserTopBar()
    private var isBuilt = false
    private var isHiding = false

    init(items: [ImageBrowserItem], currentPage: Int) {
        self.items = items
        self.currentPage = min(currentPage, items.count - 1)
        super.init(frame: .zero)
        backgroundColor = .black

        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        collectionView.backgroundColor = .clear
        collectionView.isPagingEnabled = true
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.showsVerticalScrollIndicator = false
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(ImageBrowserImageCell.self, forCellWithReuseIdentifier: ImageBrowserImageCell.reuseIdentifier)
        collectionView.register(ImageBrowserVideoCell.self, forCellWithReuseIdentifier: ImageBrowserVideoCell.reuseIdentifier)

        topBar.reportButton.isHidden = true
        topBar.onClick = { [weak self] type in
            self?.handleTopBarClick(type)
        }

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(respondsToLongPress(_:)))
        addGestureRecognizer(longPress)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        collectionView.frame = bounds
        topBar.frame = CGRect(x: 0, y: safeAreaInsets.top, width: bounds.width, height: ImageBrowserTopBar.defaultHeight)
        if layout.itemSize != bounds.size, bounds.width > 0, bounds.height > 0 {
            layout.itemSize = bounds.size
            layout.invalidateLayout()
            scrollToCurrentPage()
        }
    }

    // MARK: - Public

    func show() {
        guard let window = Self.keyWindow() else { return }
        frame = window.bounds
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.addSubview(self)
        addSubview(collectionView)
        addSubview(topBar)
        layoutIfNeeded()
        scrollToCurrentPage()

        alpha = 0
        UIView.animate(withDuration: 0.25, animations: {
            self.alpha = 1
        }, completion: { _ in
            guard !self.isHiding else { return }
            self.isBuilt = true
            self.pageNumberChanged()
        })
    }

    func hide() {
        guard !isHiding else { return }
        isHiding = true
        for case let cell as ImageBrowserBaseCell in collectionView.visibleCells {
            cell.browserWillHide()
        }
        UIView.animate(withDuration: 0.25, animations: {
            self.alpha = 0
        }, completion: { _ in
            self.removeFromSuperview()
        })
    }

    // MARK: - Private

    private func scrollToCurrentPage() {
        guard currentPage >= 0, currentPage < items.count, collectionView.bounds.width > 0 else { return }
        collectionView.layoutIfNeeded()
        collectionView.contentOffset = CGPoint(x: collectionView.bounds.width * CGFloat(currentPage), y: 0)
    }

    private func pageNumberChanged() {
        onEvent?(["type": 3, "page": currentPage])
        topBar.setPage(currentPage, total: items.count)
        for case let cell as ImageBrowserBaseCell in collectionView.visibleCells {
            cell.pageChanged(currentPage: currentPage)
        }
    }

    private func handleTopBarClick(_ type: Int) {
        if type == 5 {
            hide()
        } else if type == 6 {
            let mediaId = (currentPage >= 0 && currentPage < items.count) ? items[currentPage].mediaId : 0
            onEvent?(["type": type, "page": currentPage, "media_id": mediaId])
        }
    }

    private var isCollectionCentered: Bool {
        let width = collectionView.bounds.width
        guard width > 0 else { return false }
        let pageF = collectionView.contentOffset.x / width
        return abs(pageF - CGFloat(Int(pageF + 0.5))) <= 0.01
    }

    @objc private func respondsToLongPress(_ sender: UILongPressGestureRecognizer) {
        if sender.state == .began {
            onEvent?(["type": 7, "page": currentPage])
        }
    }

    private static func keyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.keyWindow
    }

    // MARK: - UICollectionViewDataSource

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let item = items[indexPath.item]
        let identifier = item.isVideo ? ImageBrowserVideoCell.reuseIdentifier : ImageBrowserImageCell.reuseIdentifier
        let dequeued = collectionView.dequeueReusableCell(withReuseIdentifier: identifier, for: indexPath)
        guard let cell = dequeued as? ImageBrowserBaseCell else { return dequeued }

        cell.page = indexPath.item
        cell.currentPageProvider = { [weak self] in self?.currentPage ?? -1 }
        cell.isCenteredProvider = { [weak self] in self?.isCollectionCentered ?? false }
        cell.onEvent = { [weak self] payload in self?.onEvent?(payload) }
        cell.onHideBrowser = { [weak self] in self?.hide() }
        cell.onBackgroundAlpha = { [weak self] alpha in
            self?.backgroundColor = UIColor.black.withAlphaComponent(alpha)
        }
        cell.onInteractingChanged = { [weak self] interacting in
            self?.collectionView.isScrollEnabled = !interacting
        }
        cell.configure(item: item)
        if isBuilt {
            cell.pageChanged(currentPage: currentPage)
        }
        return cell
    }

    // MARK: - UIScrollViewDelegate

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView.bounds.width > 0 else { return }
        let page = Int(scrollView.contentOffset.x / scrollView.bounds.width + 0.5)
        guard scrollView.isDecelerating || scrollView.isDragging else { return }
        guard page >= 0, page <= items.count - 1 else { return }
        if page != currentPage {
            currentPage = page
            pageNumberChanged()
        }
    }
}

final class ImageBrowserTopBar: UIView {
    static let defaultHeight: CGFloat = 50

    let pageLabel = UILabel()
    let closeButton = UIButton(type: .custom)
    let reportButton = UIButton(type: .custom)
    var onClick: ((Int) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        pageLabel.textColor = .white
        pageLabel.font = .boldSystemFont(ofSize: 16)
        pageLabel.textAlignment = .center
        pageLabel.adjustsFontSizeToFitWidth = true
        addSubview(pageLabel)

        configure(closeButton, tag: 5, imageName: "browser_close", systemName: "xmark")
        configure(reportButton, tag: 6, imageName: "browser_report", systemName: "exclamationmark.bubble")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let height = bounds.height
        let width = bounds.width
        let buttonWidth: CGFloat = 54
        pageLabel.frame = CGRect(x: width / 3, y: 0, width: width / 3, height: height)
        closeButton.frame = CGRect(x: 12, y: 0, width: buttonWidth, height: height)
        reportButton.frame = CGRect(x: width - buttonWidth - 12, y: 0, width: buttonWidth, height: height)
    }

    func setPage(_ page: Int, total: Int) {
        if total <= 1 {
            pageLabel.isHidden = true
        } else {
            pageLabel.isHidden = false
            let shadow = NSShadow()
            shadow.shadowBlurRadius = 4
            shadow.shadowOffset = CGSize(width: 0, height: 1)
            shadow.shadowColor = UIColor.darkGray
            pageLabel.attributedText = NSAttributedString(string: "\(page + 1)/\(total)", attributes: [.shadow: shadow])
        }
    }

    private func configure(_ button: UIButton, tag: Int, imageName: String, systemName: String) {
        button.tag = tag
        button.tintColor = .white
        button.layer.shadowColor = UIColor.darkGray.cgColor
        button.layer.shadowOffset = CGSize(width: 0, height: 1)
        button.layer.shadowOpacity = 1
        button.layer.shadowRadius = 4
        let image = UIImage(named: imageName)
            ?? UIImage(systemName: systemName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold))
        button.setImage(image, for: .normal)
        button.addTarget(self, action: #selector(clickButton(_:)), for: .touchUpInside)
        addSubview(button)
    }

    @objc private func clickButton(_ button: UIButton) {
        onClick?(button.tag)
    }
}
