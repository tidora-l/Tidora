import SwiftUI

struct TripSettingsSheet: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        NavigationStack {
            List {
                Section("Method") {
                    ForEach(FishingMethodOption.allCases) { method in
                        Button {
                            viewModel.selectMethod(method.rawValue)
                        } label: {
                            HStack {
                                Text(method.rawValue)
                                    .foregroundStyle(WorkbenchTheme.ink)
                                Spacer()
                                if viewModel.methodName == method.rawValue {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(WorkbenchTheme.mint)
                                }
                            }
                        }
                    }
                }

                Section("Privacy") {
                    LabeledContent("Trip visibility", value: "Private")
                }
            }
            .scrollContentBackground(.hidden)
            .background(WorkbenchTheme.pageBackground)
            .navigationTitle("Trip Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { viewModel.dismissSheet() }
                }
            }
        }
        .presentationDetents([.fraction(0.45), .medium])
        .presentationDragIndicator(.visible)
    }
}
