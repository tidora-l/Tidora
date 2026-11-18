import CoreLocation
import MapKit
import SwiftUI

struct SpotsView: View {
    @Bindable var viewModel: SpotsViewModel
    @State private var recapTrip: TripSession?

    var body: some View {
        ZStack {
            // Keep the map mounted so its camera is preserved across list toggles.
            mapExperience
                .opacity(viewModel.displayMode == .map ? 1 : 0)
                .allowsHitTesting(viewModel.displayMode == .map)
                .accessibilityHidden(viewModel.displayMode != .map)

            if viewModel.displayMode == .list {
                SpotListView(viewModel: viewModel) { trip in
                    recapTrip = trip
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .trailing).combined(with: .opacity)
                ))
                .zIndex(1)
            }
        }
        .hidesTabBar(viewModel.displayMode == .list)
        .animation(.easeInOut(duration: 0.32), value: viewModel.displayMode)
        .onAppear { viewModel.onAppear() }
        .sheet(item: $recapTrip) { trip in
            SavedTripDetailView(
                trip: trip,
                weatherSnapshot: viewModel.weatherSnapshot(for: trip.id),
                onDelete: {
                    Task {
                        await viewModel.deleteTripRecord(id: trip.id)
                        recapTrip = nil
                    }
                }
            )
        }
    }

    private var mapExperience: some View {
        ZStack {
            mapLayer
                .ignoresSafeArea(edges: .bottom)

            VStack(spacing: 0) {
                topToolbar
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                Spacer()

                HStack {
                    Spacer()
                    locateButton
                }
                .padding(.trailing, 16)
                .padding(.bottom, 12)

                if viewModel.showEmptyGuide {
                    emptyGuideCard
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                } else if viewModel.showDetailCard, let trip = viewModel.selectedTrip {
                    SpotDetailCard(trip: trip) { selected in
                        recapTrip = selected
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.bottom, 4)
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.selectedTripID)
    }

    private var mapLayer: some View {
        MapReader { proxy in
            Map(position: $viewModel.cameraPosition, interactionModes: .all) {
                UserAnnotation()
                ForEach(viewModel.mapMarkers) { marker in
                    Annotation(marker.title, coordinate: marker.coordinate, anchor: .bottom) {
                        Button {
                            viewModel.selectTrip(marker.trip)
                        } label: {
                            SpotMapMarker(
                                isSelected: viewModel.selectedTripID == marker.id,
                                title: viewModel.selectedTripID == marker.id ? marker.title : nil,
                                catchAssetName: SpotsTripVisuals.firstCatchAssetName(for: marker.trip),
                                catchCount: marker.catchCount
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            .onTapGesture { position in
                if let coordinate = proxy.convert(position, from: .local) {
                    let nearSelected = viewModel.mapMarkers.contains { marker in
                        let distance = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
                            .distance(
                                from: CLLocation(
                                    latitude: marker.coordinate.latitude,
                                    longitude: marker.coordinate.longitude
                                )
                            )
                        return distance < 80
                    }
                    if !nearSelected {
                        viewModel.clearSelection()
                    }
                }
            }
        }
    }

    private var topToolbar: some View {
        HStack(spacing: 10) {
            Text("Spots")
                .font(.system(size: 20, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
            Spacer()
            toolbarButton(systemName: "list.bullet") {
                withAnimation(.easeInOut(duration: 0.32)) {
                    viewModel.showList()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(WorkbenchTheme.surface.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
    }

    private func toolbarButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.deepSea)
                .frame(width: 34, height: 34)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(Circle())
        }
    }

    private var locateButton: some View {
        Button {
            viewModel.recenterOnUser()
        } label: {
            WorkbenchIcon(icon: .locate, size: 18, color: WorkbenchTheme.deepSea)
                .frame(width: 44, height: 44)
                .background(WorkbenchTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .shadow(color: .black.opacity(0.1), radius: 10, y: 3)
        }
        .accessibilityLabel("Locate me")
    }

    private var emptyGuideCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your trips will land here.")
                .font(.system(size: 18, weight: .semibold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
            Text("Finish a trip in Workbench with a map location, and its marker appears on this map.")
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.1), radius: 14, y: 4)
    }
}
