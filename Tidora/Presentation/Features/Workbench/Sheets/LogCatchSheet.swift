import SwiftUI

/// Legacy sheet entry point. Collect Catch now uses `CollectCatchOverlay`.
struct LogCatchSheet: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        Color.clear
            .onAppear {
                viewModel.dismissSheet()
                viewModel.openCollectCatch()
            }
    }
}
