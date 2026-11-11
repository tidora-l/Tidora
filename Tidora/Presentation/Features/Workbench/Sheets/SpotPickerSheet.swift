import SwiftUI

struct SpotPickerSheet: View {
    @Bindable var viewModel: WorkbenchViewModel
    @State private var showMapPicker = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Skip for Now") {
                        viewModel.skipSpot()
                    }
                    .foregroundStyle(WorkbenchTheme.secondary)

                    Button {
                        showMapPicker = true
                    } label: {
                        HStack(spacing: 10) {
                            WorkbenchIcon(icon: .mapPin, size: 18, color: WorkbenchTheme.deepSea)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Choose on Map")
                                    .foregroundStyle(WorkbenchTheme.ink)
                                Text("Move the map to drop a pin")
                                    .font(.caption)
                                    .foregroundStyle(WorkbenchTheme.secondary)
                            }
                            Spacer()
                            WorkbenchIcon(icon: .chevron, size: 14, color: WorkbenchTheme.secondary)
                        }
                    }
                } footer: {
                    Text("You can pick a saved spot, create one, or drop a pin on Apple Maps.")
                }

                Section("Saved Spots") {
                    ForEach(viewModel.spots) { spot in
                        Button {
                            viewModel.selectSpot(spot)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(spot.name)
                                        .foregroundStyle(WorkbenchTheme.ink)
                                    Text(spotDetail(spot))
                                        .font(.caption)
                                        .foregroundStyle(WorkbenchTheme.secondary)
                                }
                                Spacer()
                                if viewModel.selectedSpot?.id == spot.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(WorkbenchTheme.mint)
                                }
                            }
                        }
                    }
                }

                Section("Create Spot") {
                    TextField("New spot name", text: $viewModel.newSpotName)
                    Button("Add Spot") {
                        viewModel.createSpotAndSelect()
                    }
                    .disabled(viewModel.newSpotName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(WorkbenchTheme.pageBackground)
            .dismissKeyboardOnOutsideTap()
            .navigationTitle("Choose Spot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { viewModel.dismissSheet() }
                }
            }
            .fullScreenCover(isPresented: $showMapPicker) {
                NavigationStack {
                    MapSpotPickerView { spot in
                        showMapPicker = false
                        viewModel.saveMapSelectedSpot(spot)
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func spotDetail(_ spot: FishingSpotRecord) -> String {
        if let address = spot.address, !address.isEmpty {
            return address
        }
        return "\(spot.waterType) · \(spot.region)"
    }
}
