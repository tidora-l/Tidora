import Kingfisher
import SwiftUI

/// Loads a remote image URL through Kingfisher (memory + disk cache keyed by URL).
struct CachedRemoteImage: View {
    let urlString: String?
    var contentMode: SwiftUI.ContentMode = .fill
    var placeholder: Color = Color(.secondarySystemFill)

    private var url: URL? {
        guard let urlString, !urlString.isEmpty else { return nil }
        return URL(string: urlString)
    }

    var body: some View {
        Group {
            if let url {
                KFImage(url)
                    .placeholder { placeholder }
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                placeholder
            }
        }
    }
}
