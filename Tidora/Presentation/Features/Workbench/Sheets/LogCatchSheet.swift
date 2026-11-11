import SwiftUI

struct LogCatchSheet: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Species") {
                    Toggle("Unknown Species", isOn: $viewModel.useUnknownSpecies)
                    if !viewModel.useUnknownSpecies {
                        TextField("Species name", text: $viewModel.speciesName)
                    }
                }

                Section("Photo") {
                    HStack {
                        Text("Add photo")
                        Spacer()
                        PaperPlaceholderImage()
                            .frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }

                Section("Optional") {
                    TextField("Length (cm)", text: $viewModel.lengthText)
                        .keyboardType(.decimalPad)
                    DatePicker("Caught at", selection: $viewModel.caughtAt)
                    if let lure = viewModel.trip?.currentSegment?.lure {
                        LabeledContent("Bait / lure", value: lure.name)
                    }
                }

                if let error = viewModel.errorMessage {
                    Text(error).foregroundStyle(.red)
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(WorkbenchTheme.pageBackground)
            .dismissKeyboardOnOutsideTap()
            .safeAreaInset(edge: .bottom) {
                Button {
                    viewModel.saveCatch()
                } label: {
                    Text("Save Catch")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(WorkbenchTheme.mint)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 8)
                .background(WorkbenchTheme.pageBackground)
            }
            .navigationTitle("Log Catch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { viewModel.dismissSheet() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
