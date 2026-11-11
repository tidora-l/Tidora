import MapKit
import SwiftUI

struct MapSpotPickerView: View {
    @State private var viewModel = MapSpotPickerViewModel()
    var onConfirm: (FishingSpotRecord) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            mapLayer
            centerPin
            VStack(spacing: 0) {
                searchHeader
                if viewModel.isSearching, !viewModel.searchResults.isEmpty {
                    suggestionsCard
                }
                Spacer()
                bottomCard
            }
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .dismissKeyboardOnOutsideTap()
        .navigationTitle("Choose on Map")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Back") { dismiss() }
            }
        }
        .onAppear { viewModel.onAppear() }
    }

    private var mapLayer: some View {
        Map(position: $viewModel.cameraPosition, interactionModes: .all) {
            UserAnnotation()
        }
        .mapStyle(.standard(elevation: .realistic))
        .ignoresSafeArea(edges: .bottom)
        .onMapCameraChange(frequency: .continuous) { context in
            viewModel.handleCameraChange(context, isSettled: false)
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            viewModel.handleCameraChange(context, isSettled: true)
        }
    }

    private var centerPin: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(WorkbenchTheme.mint.opacity(0.22))
                    .frame(width: 44, height: 44)
                    .offset(y: -4)
                WorkbenchIcon(icon: .mapPin, size: 36, color: WorkbenchTheme.deepSea)
                    .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
            }
            Capsule()
                .fill(WorkbenchTheme.ink.opacity(viewModel.isMapMoving ? 0.18 : 0.28))
                .frame(width: viewModel.isMapMoving ? 10 : 7, height: 3)
                .offset(y: 2)
        }
        .offset(y: viewModel.isMapMoving ? -28 : -22)
        .animation(.easeOut(duration: 0.18), value: viewModel.isMapMoving)
        .allowsHitTesting(false)
    }

    private var searchHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                WorkbenchIcon(icon: .search, size: 16, color: WorkbenchTheme.secondary)
                TextField(
                    "Search address or place",
                    text: Binding(
                        get: { viewModel.searchText },
                        set: { viewModel.updateSearchQuery($0) }
                    )
                )
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .foregroundStyle(WorkbenchTheme.ink)

                if !viewModel.searchText.isEmpty {
                    Button {
                        viewModel.clearSearch()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.06), radius: 10, y: 3)

            Button {
                viewModel.recenterOnUser()
            } label: {
                WorkbenchIcon(icon: .locate, size: 18, color: WorkbenchTheme.deepSea)
                    .frame(width: 44, height: 44)
                    .background(WorkbenchTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
            }
            .accessibilityLabel("Use current location")
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var suggestionsCard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(viewModel.searchResults.enumerated()), id: \.offset) { index, item in
                    Button {
                        viewModel.selectCompletion(item)
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            WorkbenchIcon(icon: .mapPin, size: 16, color: WorkbenchTheme.mint)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(WorkbenchTheme.ink)
                                    .multilineTextAlignment(.leading)
                                if !item.subtitle.isEmpty {
                                    Text(item.subtitle)
                                        .font(.system(size: 12))
                                        .foregroundStyle(WorkbenchTheme.secondary)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)

                    if index < viewModel.searchResults.count - 1 {
                        Divider().overlay(WorkbenchTheme.hairline)
                    }
                }
            }
        }
        .frame(maxHeight: 260)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 14, y: 4)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var bottomCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let message = viewModel.locationMessage {
                Text(message)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.amber)
            }

            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(WorkbenchTheme.mint.opacity(0.18))
                        .frame(width: 42, height: 42)
                    WorkbenchIcon(icon: .mapPin, size: 20, color: WorkbenchTheme.deepSea)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.isResolvingAddress ? "Finding address…" : viewModel.placeTitle)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .lineLimit(2)
                    Text(viewModel.placeSubtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .lineLimit(2)
                    Text(
                        String(
                            format: "%.5f, %.5f",
                            viewModel.selectedCoordinate.latitude,
                            viewModel.selectedCoordinate.longitude
                        )
                    )
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(WorkbenchTheme.secondary.opacity(0.85))
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("SPOT NAME")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(WorkbenchTheme.secondary)
                TextField(
                    "Name this spot",
                    text: Binding(
                        get: { viewModel.spotName },
                        set: { viewModel.updateSpotName($0) }
                    )
                )
                .padding(12)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(WorkbenchTheme.ink)
            }

            Button {
                onConfirm(viewModel.makeSpotRecord())
            } label: {
                Text("Use This Location")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(WorkbenchTheme.mint)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
        .padding(16)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.1), radius: 18, y: 6)
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }
}
