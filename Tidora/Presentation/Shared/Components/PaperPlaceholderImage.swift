import SwiftUI

struct PaperPlaceholderImage: View {
    var body: some View {
        Image("paper")
            .resizable()
            .scaledToFill()
            .clipped()
    }
}
