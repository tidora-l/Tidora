//
//  AlbumPickerHostView.swift
//  Tidora
//

import PhotosUI
import UniformTypeIdentifiers
import UIKit

final class AlbumPickerHostView: UIView, PHPickerViewControllerDelegate {
    var onSend: (([[String: Any]]) -> Void)?
    var onPop: ((Int) -> Void)?
    var onItem: (([String: Any]) -> Void)?

    private var maxCount = 9
    private var selectionLimit = 9
    private weak var picker: PHPickerViewController?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.secondarySystemBackground
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(params: [String: Any]) {
        if let maxValue = (params["max"] as? NSNumber)?.intValue ?? Int(params["max"] as? String ?? "") {
            maxCount = Swift.max(1, maxValue)
            selectionLimit = maxCount
        }
        if let limit = (params["selectionLimit"] as? NSNumber)?.intValue {
            selectionLimit = Swift.max(1, limit)
        }
        presentPickerIfNeeded()
    }

    private func presentPickerIfNeeded() {
        guard picker == nil else { return }
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .any(of: [.images, .videos])
        config.selectionLimit = selectionLimit
        let controller = PHPickerViewController(configuration: config)
        controller.delegate = self
        picker = controller

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard let host = self.parentViewController() else {
                self.onPop?(4)
                return
            }
            host.present(controller, animated: true)
        }
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        self.picker = nil
        if results.isEmpty {
            onPop?(1)
            return
        }
        var items: [[String: Any]] = []
        let group = DispatchGroup()
        let lock = NSLock()
        for result in results.prefix(maxCount) {
            group.enter()
            result.itemProvider.loadFileRepresentation(forTypeIdentifier: UTType.item.identifier) { url, _ in
                defer { group.leave() }
                guard let url else { return }
                let temp = FileManager.default.temporaryDirectory
                    .appendingPathComponent("album_\(UUID().uuidString)_\(url.lastPathComponent)")
                try? FileManager.default.copyItem(at: url, to: temp)
                let isVideo = ["mp4", "mov", "m4v"].contains(temp.pathExtension.lowercased())
                lock.lock()
                items.append([
                    "url": temp.path,
                    "path": temp.path,
                    "type": isVideo ? "video" : "image"
                ])
                lock.unlock()
            }
        }
        group.notify(queue: .main) { [weak self] in
            self?.onSend?(items)
            if let first = items.first {
                self?.onItem?(["previewInfo": first])
            }
        }
    }

    private func parentViewController() -> UIViewController? {
        var responder: UIResponder? = self
        while let current = responder {
            if let vc = current as? UIViewController {
                return vc
            }
            responder = current.next
        }
        return UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
    }
}
