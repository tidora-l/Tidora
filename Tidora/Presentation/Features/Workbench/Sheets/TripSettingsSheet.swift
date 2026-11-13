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
                            HStack(alignment: .center, spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(WorkbenchTheme.pageBackground)
                                        .frame(width: 44, height: 44)
                                    FishingMethodIcon(method: method, size: 34)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(method.rawValue)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(WorkbenchTheme.ink)
                                    Text(method.subtitle)
                                        .font(.system(size: 12))
                                        .foregroundStyle(WorkbenchTheme.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 8)
                                if viewModel.methodName == method.rawValue {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(WorkbenchTheme.mint)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                if viewModel.phase != .ready {
                    Section("Privacy") {
                        LabeledContent("Trip visibility", value: "Private")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(WorkbenchTheme.pageBackground)
            .navigationTitle(viewModel.phase == .ready ? "Fishing Method" : "Trip Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { viewModel.dismissSheet() }
                        .disabled(viewModel.phase == .ready && !viewModel.hasChosenStartMethod)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
