import SwiftUI

struct PastTripView: View {
    @Bindable var viewModel: PastTripViewModel
    var onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Basics") {
                    TextField("Spot name (optional)", text: $viewModel.spotName)
                    Picker("Method", selection: $viewModel.methodName) {
                        ForEach(FishingMethodOption.allCases) { method in
                            Text(method.rawValue).tag(method.rawValue)
                        }
                    }
                    TextField("Total effective minutes", text: $viewModel.totalMinutesText)
                        .keyboardType(.numberPad)
                    TextField("Catch count", text: $viewModel.catchCountText)
                        .keyboardType(.numberPad)
                }

                Section("Note") {
                    Text("If lure switch times are unknown, this trip is saved without invented segments.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    TextField("Notes", text: $viewModel.notes, axis: .vertical)
                        .lineLimit(3...5)
                }

                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .dismissKeyboardOnOutsideTap()
            .navigationTitle("Add Past Trip")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try viewModel.savePastTrip()
                            onSaved()
                        } catch {
                            viewModel.errorMessage = error.localizedDescription
                        }
                    }
                }
            }
        }
    }
}
