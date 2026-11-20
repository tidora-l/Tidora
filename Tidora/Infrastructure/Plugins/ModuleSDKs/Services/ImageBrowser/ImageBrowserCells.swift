//
//  ImageBrowserCells.swift
//  Tidora
//
//  Image / video cells for ImageBrowserView (mirrors YBIBImageCell / YBIBVideoCell).
//

import AVFoundation
import Kingfisher
import UIKit

class ImageBrowserBaseCell: UICollectionViewCell, UIGestureRecognizerDelegate {
    var page = 0
    var currentPageProvider: () -> Int = { -1 }
    var isCenteredProvider: () -> Bool = { false }
    var onEvent: (([String: Any]) -> Void)?
    var onHideBrowser: (() -> Void)?
    var onBackgroundAlpha: ((CGFloat) -> Void)?
    var onInteractingChanged: ((Bool) -> Void)?

    let dismissPan = UIPanGestureRecognizer()
    let triggerDistance: CGFloat = 2
    private(set) var isInteracting = false
    private(set) var interactStartPoint = CGPoint.zero
    private let dismissScale: CGFloat = 0.22
    private let dismissVelocityY: CGFloat = 800
    private let restoreDuration: TimeInterval = 0.15

    override init(frame: CGRect) {
        super.init(frame: frame)
        dismissPan.addTarget(self, action: #selector(respondsToDismissPan(_:)))
        dismissPan.maximumNumberOfTouches = 1
        dismissPan.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        if isInteracting {
            restoreInteraction(duration: 0)
        }
        super.prepareForReuse()
    }

    // MARK: - Overridable

    var interactiveView: UIView { contentView }
    func configure(item: ImageBrowserItem) {}
    func pageChanged(currentPage: Int) {}
    func browserWillHide() {}
    func canHandleDismissPan() -> Bool { true }
    func shouldBeginInteraction(point: CGPoint, velocity: CGPoint) -> Bool { false }
    func interactionDidBegin() {}
    func interactionWillRestore() {}
    func interactionDidRestore() {}

    func hideBrowserFromInteraction() {
        onHideBrowser?()
    }

    // MARK: - Pan to dismiss

    @objc private func respondsToDismissPan(_ pan: UIPanGestureRecognizer) {
        guard canHandleDismissPan() else { return }
        let point = pan.location(in: self)
        let containerSize = bounds.size

        switch pan.state {
        case .began:
            interactStartPoint = point
        case .ended, .cancelled, .failed:
            guard isInteracting else { return }
            let velocity = pan.velocity(in: interactiveView)
            let velocityArrive = abs(velocity.y) > dismissVelocityY
            let distanceArrive = abs(point.y - interactStartPoint.y) > containerSize.height * dismissScale
            if velocityArrive || distanceArrive {
                hideBrowserFromInteraction()
                isInteracting = false
            } else {
                restoreInteraction(duration: restoreDuration)
            }
        case .changed:
            if isInteracting {
                interactiveView.center = point
                let offset = abs(point.y - interactStartPoint.y)
                let scale = min(1, max(0.35, 1 - offset / (containerSize.height * 1.2)))
                interactiveView.transform = CGAffineTransform(scaleX: scale, y: scale)
                let alpha = min(1, max(0, 1 - offset / (containerSize.height * 0.7)))
                onBackgroundAlpha?(alpha)
            } else {
                guard interactStartPoint != .zero,
                      currentPageProvider() == page,
                      isCenteredProvider() else { return }
                let velocity = pan.velocity(in: interactiveView)
                guard shouldBeginInteraction(point: point, velocity: velocity) else { return }

                interactStartPoint = point
                let startFrame = interactiveView.frame
                guard startFrame.width > 0, startFrame.height > 0 else { return }
                interactiveView.layer.anchorPoint = CGPoint(x: point.x / startFrame.width, y: point.y / startFrame.height)
                interactiveView.isUserInteractionEnabled = false
                interactiveView.center = point
                interactionDidBegin()
                onInteractingChanged?(true)
                isInteracting = true
            }
        default:
            break
        }
    }

    func restoreInteraction(duration: TimeInterval) {
        interactionWillRestore()
        let containerSize = bounds.size
        let animations = {
            self.onBackgroundAlpha?(1)
            let anchorPoint = self.interactiveView.layer.anchorPoint
            self.interactiveView.center = CGPoint(x: containerSize.width * anchorPoint.x, y: containerSize.height * anchorPoint.y)
            self.interactiveView.transform = .identity
        }
        let completion: (Bool) -> Void = { _ in
            self.interactiveView.layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            self.interactiveView.center = CGPoint(x: containerSize.width * 0.5, y: containerSize.height * 0.5)
            self.interactiveView.isUserInteractionEnabled = true
            self.onInteractingChanged?(false)
            self.interactionDidRestore()
            self.interactStartPoint = .zero
            self.isInteracting = false
        }
        if duration <= 0 {
            animations()
            completion(false)
        } else {
            UIView.animate(withDuration: duration, animations: animations, completion: completion)
        }
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    static func fitFrame(containerSize: CGSize, imageSize: CGSize) -> CGRect {
        guard containerSize.width > 0, containerSize.height > 0, imageSize.width > 0, imageSize.height > 0 else {
            return .zero
        }
        if imageSize.width / imageSize.height >= containerSize.width / containerSize.height {
            let height = containerSize.width * (imageSize.height / imageSize.width)
            return CGRect(x: 0, y: (containerSize.height - height) / 2, width: containerSize.width, height: height)
        }
        let width = containerSize.height * (imageSize.width / imageSize.height)
        return CGRect(x: (containerSize.width - width) / 2, y: 0, width: width, height: containerSize.height)
    }
}

// MARK: - Image cell

final class ImageBrowserImageCell: ImageBrowserBaseCell, UIScrollViewDelegate {
    static let reuseIdentifier = "ImageBrowserImageCell"

    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    private let maskInfoView = ImageBrowserMaskView()
    private let statusView = ImageBrowserStatusView()
    private var item: ImageBrowserItem?
    private var lastLayoutSize = CGSize.zero

    override var interactiveView: UIView { scrollView }

    override init(frame: CGRect) {
        super.init(frame: frame)
        scrollView.delegate = self
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.decelerationRate = .fast
        scrollView.contentInsetAdjustmentBehavior = .never
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        scrollView.addSubview(imageView)
        scrollView.addSubview(maskInfoView)
        maskInfoView.isHidden = true
        contentView.addSubview(scrollView)
        contentView.addSubview(statusView)

        maskInfoView.onAction = { [weak self] eventType in
            guard let self else { return }
            self.onEvent?(["type": eventType, "page": self.page, "media_id": self.item?.mediaId ?? 0])
        }

        let tapSingle = UITapGestureRecognizer(target: self, action: #selector(respondsToTapSingle))
        tapSingle.numberOfTapsRequired = 1
        let tapDouble = UITapGestureRecognizer(target: self, action: #selector(respondsToTapDouble(_:)))
        tapDouble.numberOfTapsRequired = 2
        tapSingle.require(toFail: tapDouble)
        tapSingle.require(toFail: dismissPan)
        tapDouble.require(toFail: dismissPan)
        addGestureRecognizer(tapSingle)
        addGestureRecognizer(tapDouble)
        addGestureRecognizer(dismissPan)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !isInteracting, bounds.size != lastLayoutSize else { return }
        lastLayoutSize = bounds.size
        scrollView.frame = bounds
        maskInfoView.frame = bounds
        statusView.frame = bounds
        updateImageLayout()
    }

    override func prepareForReuse() {
        imageView.kf.cancelDownloadTask()
        item?.thumbObserver = nil
        scrollView.zoomScale = 1
        statusView.hide()
        super.prepareForReuse()
    }

    override func configure(item: ImageBrowserItem) {
        self.item?.thumbObserver = nil
        self.item = item
        imageView.kf.cancelDownloadTask()
        imageView.image = nil
        scrollView.zoomScale = 1
        statusView.hide()

        maskInfoView.isHidden = item.maskInfo == nil
        if let maskInfo = item.maskInfo {
            maskInfoView.info = maskInfo
        }

        if let path = item.imagePath {
            if let image = UIImage(contentsOfFile: path) {
                setImage(image)
            } else {
                showFailure(text: "Image is invalid")
            }
            return
        }

        if let thumb = item.thumbImage {
            setImage(thumb)
        }
        item.thumbObserver = { [weak self, weak item] image in
            guard let self, let item, self.item === item, self.imageView.image == nil, let image else { return }
            self.setImage(image)
        }

        guard let url = item.imageURL else {
            showFailure(text: "Image is invalid")
            return
        }
        if imageView.image == nil {
            statusView.showLoading()
        }
        imageView.kf.setImage(with: url, placeholder: item.thumbImage) { [weak self, weak item] result in
            guard let self, let item, self.item === item else { return }
            switch result {
            case .success(let value):
                self.statusView.hide()
                self.setImage(value.image)
            case .failure(let error):
                if error.isTaskCancelled || error.isNotCurrentTask { return }
                self.showFailure(text: "Download failed")
            }
        }
    }

    override func canHandleDismissPan() -> Bool {
        imageView.image != nil && !imageView.frame.isEmpty
    }

    override func shouldBeginInteraction(point: CGPoint, velocity: CGPoint) -> Bool {
        guard !scrollView.isZooming else { return false }
        let start = interactStartPoint
        let offsetY = scrollView.contentOffset.y
        let height = scrollView.bounds.height
        let distanceArrive = abs(point.x - start.x) < 4 && abs(velocity.x) < 500
        let upArrive = point.y - start.y > triggerDistance && offsetY <= 1
        let downArrive = point.y - start.y < -triggerDistance
            && offsetY + height >= max(scrollView.contentSize.height, height) - 1
        return (upArrive || downArrive) && distanceArrive
    }

    override func interactionDidBegin() {
        scrollView.isScrollEnabled = false
    }

    override func interactionDidRestore() {
        scrollView.isScrollEnabled = true
    }

    private func setImage(_ image: UIImage) {
        imageView.image = image
        updateImageLayout()
    }

    private func showFailure(text: String) {
        if imageView.image == nil {
            setImage(UIImage(named: "paper") ?? UIImage())
        }
        statusView.showText(text)
    }

    private func updateImageLayout() {
        let containerSize = bounds.size
        guard let image = imageView.image else {
            imageView.frame = .zero
            return
        }
        let frame = Self.fitFrame(containerSize: containerSize, imageSize: image.size)
        scrollView.zoomScale = 1
        scrollView.contentSize = CGSize(width: max(containerSize.width, frame.width), height: max(containerSize.height, frame.height))
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = maximumZoomScale(containerSize: containerSize, image: image)
        imageView.frame = frame
    }

    private func maximumZoomScale(containerSize: CGSize, image: UIImage) -> CGFloat {
        let screenScale = max(traitCollection.displayScale, 1)
        guard containerSize.width > 0, containerSize.height > 0 else { return 1 }
        let widthScale = image.size.width * image.scale / screenScale / containerSize.width
        let heightScale = image.size.height * image.scale / screenScale / containerSize.height
        return max(max(widthScale, heightScale), 1) * 1.5
    }

    @objc private func respondsToTapSingle() {
        statusView.hide()
        onHideBrowser?()
    }

    @objc private func respondsToTapDouble(_ tap: UITapGestureRecognizer) {
        guard let zoomView = viewForZooming(in: scrollView) else { return }
        let point = tap.location(in: zoomView)
        guard zoomView.bounds.contains(point) else { return }
        if scrollView.zoomScale == scrollView.maximumZoomScale {
            scrollView.setZoomScale(1, animated: true)
        } else {
            scrollView.zoom(to: CGRect(x: point.x, y: point.y, width: 1, height: 1), animated: true)
        }
    }

    // MARK: - UIScrollViewDelegate

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        maskInfoView.isHidden ? imageView : nil
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        var frame = imageView.frame
        let scrollSize = scrollView.bounds.size
        frame.origin.y = frame.height > scrollSize.height ? 0 : (scrollSize.height - frame.height) / 2
        frame.origin.x = frame.width > scrollSize.width ? 0 : (scrollSize.width - frame.width) / 2
        imageView.frame = frame
    }
}

// MARK: - Video cell

final class ImageBrowserVideoCell: ImageBrowserBaseCell {
    static let reuseIdentifier = "ImageBrowserVideoCell"

    private let videoView = UIView()
    private let thumbImageView = UIImageView()
    private let playButton = UIButton(type: .custom)
    private let actionBar = ImageBrowserVideoActionBar()
    private let statusView = ImageBrowserStatusView()
    private let tapGesture = UITapGestureRecognizer()

    private var item: ImageBrowserItem?
    private var player: AVPlayer?
    private var playerItem: AVPlayerItem?
    private var playerLayer: AVPlayerLayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    private var isPlaying = false
    private var isFinished = false
    private var isPlayFailed = false
    private var isActive = true
    private var autoPlayCount = 0

    override var interactiveView: UIView { videoView }

    override init(frame: CGRect) {
        super.init(frame: frame)
        thumbImageView.contentMode = .scaleAspectFit
        thumbImageView.layer.masksToBounds = true
        videoView.addSubview(thumbImageView)

        actionBar.isHidden = true
        actionBar.onPlay = { [weak self] in self?.startPlay() }
        actionBar.onPause = { [weak self] in self?.pause() }
        actionBar.onSeek = { [weak self] value in self?.seek(to: value) }
        videoView.addSubview(actionBar)

        playButton.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        playButton.tintColor = .white
        playButton.setImage(
            UIImage(systemName: "play.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 64)),
            for: .normal
        )
        playButton.layer.shadowColor = UIColor.darkGray.cgColor
        playButton.layer.shadowOffset = CGSize(width: 0, height: 1)
        playButton.layer.shadowOpacity = 1
        playButton.layer.shadowRadius = 4
        playButton.isHidden = true
        playButton.addTarget(self, action: #selector(clickPlayButton), for: .touchUpInside)
        videoView.addSubview(playButton)

        contentView.addSubview(videoView)
        contentView.addSubview(statusView)

        tapGesture.addTarget(self, action: #selector(respondsToTap))
        videoView.addGestureRecognizer(tapGesture)
        dismissPan.cancelsTouchesInView = false
        tapGesture.require(toFail: dismissPan)
        videoView.addGestureRecognizer(dismissPan)

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(applicationWillResignActive), name: UIApplication.willResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(applicationDidBecomeActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(audioRouteChanged(_:)), name: AVAudioSession.routeChangeNotification, object: nil)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !isInteracting else { return }
        let size = bounds.size
        let padding = window?.safeAreaInsets ?? .zero
        videoView.frame = bounds
        statusView.frame = bounds
        updateThumbLayout()
        let barHeight = ImageBrowserVideoActionBar.defaultHeight
        actionBar.frame = CGRect(
            x: padding.left,
            y: size.height - barHeight - padding.bottom - 10,
            width: size.width - padding.left - padding.right,
            height: barHeight
        )
        playButton.center = CGPoint(x: size.width / 2, y: size.height / 2)
        playerLayer?.frame = videoView.bounds
    }

    override func prepareForReuse() {
        item?.thumbObserver = nil
        thumbImageView.image = nil
        statusView.hide()
        reset()
        super.prepareForReuse()
    }

    override func configure(item: ImageBrowserItem) {
        self.item?.thumbObserver = nil
        self.item = item
        thumbImageView.image = nil
        statusView.hide()
        autoPlayCount = item.autoPlayCount

        if let thumb = item.thumbImage {
            setThumb(thumb)
        }
        item.thumbObserver = { [weak self, weak item] image in
            guard let self, let item, self.item === item, let image else { return }
            self.setThumb(image)
        }
        item.loadFirstFrameIfNeeded()

        guard item.videoURL != nil else {
            statusView.showText("Video is invalid")
            return
        }
        playButton.isHidden = false
    }

    override func pageChanged(currentPage: Int) {
        if currentPage != page {
            reset()
            statusView.hideLoading()
            if isInteracting {
                restoreInteraction(duration: 0)
            }
        } else if item?.videoURL != nil, !isPlaying {
            if !autoPlay() {
                playButton.isHidden = false
            }
        }
    }

    override func browserWillHide() {
        reset(notify: false)
    }

    override func canHandleDismissPan() -> Bool {
        thumbImageView.image != nil || isPlaying
    }

    override func shouldBeginInteraction(point: CGPoint, velocity: CGPoint) -> Bool {
        let start = interactStartPoint
        if !actionBar.isHidden, actionBar.frame.contains(convert(start, to: videoView)) {
            return false
        }
        return abs(point.y - start.y) > triggerDistance && abs(point.x - start.x) < 4 && abs(velocity.x) < 500
    }

    override func interactionDidBegin() {
        actionBar.isHidden = true
    }

    override func interactionWillRestore() {
        if isPlaying {
            actionBar.isHidden = false
        }
    }

    override func hideBrowserFromInteraction() {
        item?.thumbObserver = nil
        thumbImageView.isHidden = false
        autoPlayCount = 0
        reset()
        actionBar.isHidden = true
        playButton.isHidden = true
        onHideBrowser?()
    }

    // MARK: - Playback

    private func setThumb(_ image: UIImage) {
        if !isPlaying {
            thumbImageView.isHidden = false
        }
        if thumbImageView.image == nil {
            thumbImageView.image = image
            updateThumbLayout()
        }
    }

    private func updateThumbLayout() {
        guard let image = thumbImageView.image else { return }
        thumbImageView.frame = Self.fitFrame(containerSize: bounds.size, imageSize: image.size)
    }

    @discardableResult
    private func autoPlay() -> Bool {
        guard autoPlayCount > 0 else { return false }
        autoPlayCount -= 1
        item?.autoPlayCount = autoPlayCount
        preparePlay()
        return true
    }

    private func preparePlay() {
        guard let url = item?.videoURL else { return }
        isPlayFailed = false
        isFinished = false
        playButton.isHidden = true

        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self, !self.isPlaying, !self.isPlayFailed, self.page == self.currentPageProvider() else { return }
            self.statusView.showLoading()
        }

        guard playerLayer == nil else {
            seek(to: 0)
            return
        }
        let playerItem = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: playerItem)
        player.isMuted = item?.muted ?? false
        let layer = AVPlayerLayer(player: player)
        layer.frame = videoView.bounds
        videoView.layer.insertSublayer(layer, above: thumbImageView.layer)
        self.playerItem = playerItem
        self.player = player
        self.playerLayer = layer

        statusObservation = playerItem.observe(\.status, options: [.new]) { [weak self] observed, _ in
            Task { @MainActor [weak self] in
                guard let self, self.playerItem === observed else { return }
                self.playerItemStatusChanged()
            }
        }
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 1), queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                let seconds = CMTimeGetSeconds(time)
                self?.actionBar.setCurrentValue(seconds.isFinite ? Float(Int(seconds)) : 0)
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: playerItem,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.finishPlay()
            }
        }
    }

    private func playerItemStatusChanged() {
        guard isActive, let playerItem else { return }
        switch playerItem.status {
        case .readyToPlay:
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(150))
                guard let self, self.playerItem === playerItem else { return }
                self.startPlay()
                let duration = CMTimeGetSeconds(playerItem.duration)
                self.actionBar.setMaxValue(duration.isFinite ? Float(duration) : 0)
            }
        case .failed, .unknown:
            isPlayFailed = true
            statusView.hideLoading()
            statusView.showToast("Video error")
            reset()
        @unknown default:
            break
        }
    }

    private func startPlay() {
        if isFinished {
            preparePlay()
            return
        }
        guard let player else { return }
        isPlaying = true
        player.play()
        actionBar.setPlaying(true)
        actionBar.isHidden = false
        playButton.isHidden = true
        statusView.hideLoading()
    }

    private func pause() {
        guard let player else { return }
        player.pause()
        playButton.isHidden = false
        actionBar.setPlaying(false)
    }

    private func seek(to seconds: Float) {
        guard let player else { return }
        let time = CMTime(seconds: Double(seconds), preferredTimescale: player.currentTime().timescale)
        guard time.isValid, !time.isIndefinite else { return }
        let tolerance = CMTime(value: 1, timescale: 1000)
        player.seek(to: time, toleranceBefore: tolerance, toleranceAfter: tolerance) { [weak self, weak player] finished in
            Task { @MainActor in
                guard finished, let self, let player, player === self.player else { return }
                self.startPlay()
            }
        }
    }

    private func finishPlay(notify: Bool = true) {
        playButton.isHidden = false
        actionBar.setPlaying(false)
        actionBar.setCurrentValue(0)
        actionBar.isHidden = true
        isFinished = true
        if isPlaying, notify {
            onEvent?(["type": 4, "page": page, "media_id": item?.mediaId ?? 0])
        }
        isPlaying = false
    }

    private func reset(notify: Bool = true) {
        if let timeObserver {
            player?.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        statusObservation?.invalidate()
        statusObservation = nil
        player?.pause()
        playerItem = nil
        player = nil
        playerLayer?.removeFromSuperlayer()
        playerLayer = nil
        finishPlay(notify: notify)
    }

    // MARK: - Events

    @objc private func clickPlayButton() {
        if isPlaying {
            startPlay()
        } else {
            preparePlay()
        }
    }

    @objc private func respondsToTap() {
        actionBar.isHidden.toggle()
    }

    @objc private func applicationWillResignActive() {
        isActive = false
        pause()
    }

    @objc private func applicationDidBecomeActive() {
        isActive = true
    }

    @objc private func audioRouteChanged(_ notification: Notification) {
        let rawReason = (notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue ?? 0
        guard AVAudioSession.RouteChangeReason(rawValue: rawReason) == .oldDeviceUnavailable else { return }
        Task { @MainActor [weak self] in
            self?.pause()
        }
    }
}

// MARK: - Mask view

final class ImageBrowserMaskView: UIView {
    var onAction: ((Int) -> Void)?
    var info: [String: Any] = [:] {
        didSet { apply(info) }
    }

    private let imageView = UIImageView()
    private let titleLabel = UILabel()
    private let descLabel = UILabel()
    private let tapButton = UIButton(type: .custom)
    private let clickButton = UIButton(type: .custom)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(red: 0, green: 0, blue: 0, alpha: 0.95)

        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)

        for label in [titleLabel, descLabel] {
            label.textColor = .white
            label.textAlignment = .center
            label.numberOfLines = 1
            label.adjustsFontSizeToFitWidth = true
            label.font = .systemFont(ofSize: 16)
            addSubview(label)
        }
        descLabel.isHidden = true

        tapButton.isHidden = true
        tapButton.titleLabel?.font = .systemFont(ofSize: 14)
        tapButton.addTarget(self, action: #selector(tapButtonEvent), for: .touchUpInside)
        addSubview(tapButton)

        clickButton.layer.cornerRadius = 8
        clickButton.backgroundColor = .white
        clickButton.setTitleColor(.black, for: .normal)
        clickButton.titleLabel?.font = .systemFont(ofSize: 14)
        clickButton.isHidden = true
        clickButton.addTarget(self, action: #selector(clickButtonEvent), for: .touchUpInside)
        addSubview(clickButton)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let height = bounds.height
        let width = bounds.width
        var top = height / 2 - 100
        let imageWidth: CGFloat = 64
        imageView.frame = CGRect(x: (width - imageWidth) / 2, y: top, width: imageWidth, height: imageWidth)
        top += imageWidth
        titleLabel.frame = CGRect(x: 24, y: top + 8, width: width - 48, height: 28)
        top += 36
        if !descLabel.isHidden {
            descLabel.frame = CGRect(x: titleLabel.frame.minX, y: top + 6, width: titleLabel.frame.width, height: titleLabel.frame.height)
            top += 34
        }
        if !tapButton.isHidden {
            tapButton.frame = CGRect(x: (width - 120) / 2, y: top + 10, width: 120, height: 42)
        } else if !clickButton.isHidden {
            clickButton.frame = CGRect(x: (width - 255) / 2, y: top + 30, width: 255, height: 44)
        }
    }

    private func apply(_ info: [String: Any]) {
        if let iconUrl = info["icon_url"] as? String {
            if iconUrl.hasPrefix("http") {
                imageView.kf.setImage(with: URL(string: iconUrl))
            } else if let data = FileManager.default.contents(atPath: iconUrl) {
                imageView.image = UIImage(data: data)
            } else {
                imageView.image = nil
            }
        }
        if info["title"] != nil {
            titleLabel.text = info["title"] as? String
        }
        descLabel.isHidden = true
        if info["desc"] != nil {
            descLabel.text = info["desc"] as? String
            descLabel.isHidden = false
        }

        var type = 1
        if info["type"] != nil {
            type = ImageBrowserValue.int(info["type"])
        }
        tapButton.isHidden = true
        clickButton.isHidden = true
        if type == 1 {
            if let tapTitle = info["tap_title"] as? String {
                let title = NSAttributedString(string: tapTitle, attributes: [
                    .underlineStyle: NSUnderlineStyle.single.rawValue,
                    .foregroundColor: UIColor.white
                ])
                tapButton.setAttributedTitle(title, for: .normal)
                tapButton.isHidden = false
            }
        } else if let clickTitle = info["click_title"] as? String {
            clickButton.setTitle(clickTitle, for: .normal)
            clickButton.isHidden = false
        }
        setNeedsLayout()
    }

    @objc private func tapButtonEvent() {
        onAction?(1)
    }

    @objc private func clickButtonEvent() {
        onAction?(2)
    }
}

// MARK: - Video action bar

final class ImageBrowserVideoActionBar: UIView {
    static let defaultHeight: CGFloat = 50

    var onPlay: (() -> Void)?
    var onPause: (() -> Void)?
    var onSeek: ((Float) -> Void)?

    private let playButton = UIButton(type: .custom)
    private let preTimeLabel = UILabel()
    private let sufTimeLabel = UILabel()
    private let slider = UISlider()
    private var isPlayingState = false
    private var isDragging = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        playButton.tintColor = .white
        playButton.addTarget(self, action: #selector(clickPlayButton), for: .touchUpInside)
        addSubview(playButton)

        for label in [preTimeLabel, sufTimeLabel] {
            label.textColor = .white
            label.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            label.textAlignment = .center
            label.text = Self.format(0)
            addSubview(label)
        }

        slider.minimumTrackTintColor = .white
        slider.maximumTrackTintColor = UIColor.white.withAlphaComponent(0.3)
        slider.setThumbImage(Self.thumbImage(), for: .normal)
        slider.addTarget(self, action: #selector(sliderTouchDown), for: .touchDown)
        slider.addTarget(self, action: #selector(sliderValueChanged), for: .valueChanged)
        slider.addTarget(self, action: #selector(sliderTouchUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        addSubview(slider)
        setPlaying(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width
        let height = bounds.height
        let labelWidth: CGFloat = 55
        let buttonWidth: CGFloat = 44
        let labelOffset: CGFloat = 10
        playButton.frame = CGRect(x: 10, y: 0, width: buttonWidth, height: height)
        preTimeLabel.frame = CGRect(x: playButton.frame.maxX, y: 0, width: labelWidth, height: height)
        sufTimeLabel.frame = CGRect(x: width - labelWidth - labelOffset, y: 0, width: labelWidth, height: height)
        slider.frame = CGRect(x: preTimeLabel.frame.maxX, y: 0, width: sufTimeLabel.frame.minX - preTimeLabel.frame.maxX, height: height)
    }

    func setPlaying(_ playing: Bool) {
        isPlayingState = playing
        let name = playing ? "pause.fill" : "play.fill"
        playButton.setImage(UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18)), for: .normal)
    }

    func setMaxValue(_ value: Float) {
        slider.maximumValue = value
        sufTimeLabel.text = Self.format(value)
    }

    func setCurrentValue(_ value: Float) {
        guard !isDragging else { return }
        slider.value = value
        preTimeLabel.text = Self.format(value)
    }

    @objc private func clickPlayButton() {
        if isPlayingState {
            onPause?()
        } else {
            onPlay?()
        }
    }

    @objc private func sliderTouchDown() {
        isDragging = true
    }

    @objc private func sliderValueChanged() {
        preTimeLabel.text = Self.format(slider.value)
    }

    @objc private func sliderTouchUp() {
        isDragging = false
        onSeek?(slider.value)
    }

    private static func format(_ value: Float) -> String {
        let total = max(0, Int(value))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    private static func thumbImage() -> UIImage {
        let size = CGSize(width: 12, height: 12)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.white.setFill()
            context.cgContext.fillEllipse(in: CGRect(origin: .zero, size: size))
        }
    }
}

// MARK: - Status view

final class ImageBrowserStatusView: UIView {
    private let spinner = UIActivityIndicatorView(style: .large)
    private let textLabel = UILabel()
    private var toastToken = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isHidden = true
        spinner.color = .white
        spinner.hidesWhenStopped = true
        addSubview(spinner)
        textLabel.textColor = .white
        textLabel.font = .systemFont(ofSize: 14)
        textLabel.textAlignment = .center
        textLabel.numberOfLines = 0
        addSubview(textLabel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        spinner.center = CGPoint(x: bounds.midX, y: bounds.midY)
        textLabel.frame = CGRect(x: 24, y: bounds.midY + 30, width: bounds.width - 48, height: 40)
    }

    func showLoading() {
        toastToken += 1
        isHidden = false
        textLabel.isHidden = true
        spinner.startAnimating()
    }

    func showText(_ text: String) {
        toastToken += 1
        isHidden = false
        spinner.stopAnimating()
        textLabel.text = text
        textLabel.isHidden = false
    }

    func showToast(_ text: String) {
        showText(text)
        let token = toastToken
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard let self, self.toastToken == token else { return }
            self.hide()
        }
    }

    func hideLoading() {
        guard spinner.isAnimating else { return }
        hide()
    }

    func hide() {
        toastToken += 1
        spinner.stopAnimating()
        textLabel.isHidden = true
        isHidden = true
    }
}
