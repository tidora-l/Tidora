import Kingfisher
import SwiftUI

/// Renders a catch photo from local cache first, then persisted/public URL.
/// Does not invent placeholder artwork when no real photo exists.
struct CatchPhotoImage: View {
    let fileName: String?
    var photoURL: String? = nil
    var assetName: String? = nil
    var contentMode: SwiftUI.ContentMode = .fit

    private var remoteURL: URL? {
        if let photoURL,
           let url = URL(string: photoURL),
           !photoURL.isEmpty {
            return url
        }
        return CatchPhotoStore.publicURL(for: fileName)
    }

    private var resolvedAssetName: String? {
        guard let assetName, !assetName.isEmpty, assetName != "paper" else { return nil }
        return assetName
    }

    var body: some View {
        Group {
            if let local = CatchPhotoStore.loadImage(fileName: fileName) {
                Image(uiImage: local)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else if let url = remoteURL {
                KFImage(url)
                    .cacheMemoryOnly(false)
                    .cacheOriginalImage()
                    .fade(duration: 0.18)
                    .placeholder { Color(.secondarySystemFill) }
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else if let resolvedAssetName, UIImage(named: resolvedAssetName) != nil {
                Image(resolvedAssetName)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Color(.secondarySystemFill)
            }
        }
    }
}
