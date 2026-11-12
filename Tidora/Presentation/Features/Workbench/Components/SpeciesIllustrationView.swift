import SwiftUI
import UIKit

struct SpeciesIllustrationView: View {
    var assetName: String?
    var fallbackIcon: WorkbenchAssetIcon = .fish
    var size: CGFloat = 40

    var body: some View {
        Group {
            if let assetName, UIImage(named: assetName) != nil {
                Image(assetName)
                    .resizable()
                    .renderingMode(.original)
                    .scaledToFit()
            } else {
                WorkbenchIcon(icon: fallbackIcon, size: size * 0.45, color: WorkbenchTheme.deepSea)
            }
        }
        .frame(width: size, height: size)
    }
}
