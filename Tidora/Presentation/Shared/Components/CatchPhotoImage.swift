import Kingfisher
import SwiftUI

/// Renders a catch photo from local cache first, then persisted/public URL.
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

    var body: some View {
        Group {
            if let local = CatchPhotoStore.loadImage(fileName: fileName) {
                Image(uiImage: local)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else if let url = remoteURL {
                KFImage(url)
                    .placeholder { ProgressView() }
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else if let assetName, UIImage(named: assetName) != nil {
                Image(assetName)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Color.clear
            }
        }
    }
}
