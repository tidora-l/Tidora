import SwiftUI

struct RootShellView: View {
    let composition: AppComposition

    var body: some View {
        TabView {
            WorkbenchView(
                viewModel: composition.workbenchViewModel,
                makePastTripViewModel: composition.makePastTripViewModel
            )
            .tabItem {
                Label("Workbench", systemImage: "water.waves")
            }

            StoriesView(viewModel: composition.storiesViewModel)
                .tabItem {
                    Label("Stories", systemImage: "text.bubble")
                }

            SpotsView(viewModel: composition.spotsViewModel)
                .tabItem {
                    Label("Spots", systemImage: "mappin.and.ellipse")
                }

            DebriefView(viewModel: composition.debriefViewModel)
                .tabItem {
                    Label("Insights", systemImage: "chart.line.uptrend.xyaxis")
                }

            AnglerView(viewModel: composition.anglerViewModel)
                .tabItem {
                    Label("Angler", systemImage: "person.crop.circle")
                }
        }
        .tint(WorkbenchTheme.mint)
        .dismissKeyboardOnOutsideTap()
    }
}
