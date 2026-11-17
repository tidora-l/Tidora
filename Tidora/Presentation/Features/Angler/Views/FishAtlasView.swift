import SwiftUI

/// Personal fish atlas — sub-page without system navigation bar; cards open as overlays.
struct FishAtlasView: View {
    let stats: [InsightsSpeciesStat]
    @State private var selectedStat: InsightsSpeciesStat?

    var body: some View {
        ZStack {
            InsightsSpeciesGridView(
                stats: stats,
                showsNavigationChrome: false
            ) { stat in
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    selectedStat = stat
                }
            }
            .tidoraSubpage("Field Guide", eyebrow: "ATLAS")

            if let selectedStat {
                FishAtlasSpeciesCardPopup(stat: selectedStat) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        self.selectedStat = nil
                    }
                }
                .zIndex(1)
            }
        }
    }
}
