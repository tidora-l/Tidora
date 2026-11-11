import SwiftUI

struct MoreDetailsSheet: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Conditions") {
                    TextField("Weather", text: $viewModel.weatherNote)
                    TextField("Tide", text: $viewModel.tideNote)
                }
                Section("Notes") {
                    TextField("Trip notes", text: $viewModel.notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(WorkbenchTheme.pageBackground)
            .dismissKeyboardOnOutsideTap()
            .navigationTitle("More Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { viewModel.dismissSheet() }
                }
            }
        }
        .presentationDetents([.fraction(0.42), .medium])
        .presentationDragIndicator(.visible)
    }
}
