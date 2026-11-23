import SwiftUI
import UIKit

/// Circular angler avatar for challenge surfaces.
/// Prefers a local image (current user), then a remote URL, then initials.
struct ChallengeUserAvatar: View {
    let name: String
    var localImage: UIImage? = nil
    var remoteURL: String? = nil
    var size: CGFloat = 74
    var fontSize: CGFloat? = nil
    var showsRing: Bool = true

    private var resolvedFont: CGFloat {
        fontSize ?? max(11, size * 0.3)
    }

    var body: some View {
        Group {
            if let localImage {
                Image(uiImage: localImage)
                    .resizable()
                    .scaledToFill()
            } else if let remoteURL, !remoteURL.isEmpty {
                CachedRemoteImage(urlString: remoteURL, contentMode: .fill)
            } else {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.18, green: 0.42, blue: 0.48),
                            WorkbenchTheme.deepSea,
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Text(initials(name))
                        .font(.system(size: resolvedFont, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            if showsRing {
                Circle().stroke(.white.opacity(0.22), lineWidth: 1.5)
            }
        }
    }

    private func initials(_ name: String) -> String {
        let parts = name.split(separator: " ").prefix(2)
        let value = parts.compactMap(\.first).map(String.init).joined()
        return value.isEmpty ? "?" : value.uppercased()
    }
}
