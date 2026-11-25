import SwiftUI

struct DebriefView: View {
    @Bindable var viewModel: DebriefViewModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                pageHeader
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WorkbenchTheme.pageBackground)

                Group {
                    if viewModel.isLoading && viewModel.report == nil {
                        PageLoadingView(style: .embedded, message: "Loading insights…")
                    } else if let message = viewModel.errorMessage, viewModel.report == nil {
                        refreshableScroll {
                            PhasePlaceholderView(
                                title: "Unable to load insights",
                                message: message,
                                onRetry: { Task { await viewModel.refreshFromPull() } }
                            )
                        }
                    } else if let report = viewModel.report, report.filteredTripCount == 0, viewModel.allTrips.isEmpty {
                        refreshableScroll {
                            PhasePlaceholderView(
                                title: "No insights yet",
                                message: "Complete a trip in Workbench to build your fishing review.",
                                onRetry: { Task { await viewModel.refreshFromPull() } }
                            )
                        }
                    } else if let report = viewModel.report {
                        refreshableScroll {
                            VStack(alignment: .leading, spacing: 16) {
                                filterBar(report: report)

                                if report.filteredTripCount == 0 {
                                    emptyRangeCard
                                } else {
                                    InsightsHeroCard(overview: report.overview)

                                    InsightsTripChartSection(
                                        bars: viewModel.chartTripBars,
                                        chartWindow: $viewModel.chartWindow,
                                        selectedID: viewModel.selectedTripBarID,
                                        onSelect: viewModel.selectTripBar,
                                        onOpenTrip: viewModel.openSelectedTrip
                                    )

                                    InsightsWhatWorkedSection(
                                        choiceKind: $viewModel.choiceKind,
                                        stats: viewModel.activeChoiceStats,
                                        maxRate: viewModel.maxChoiceRate,
                                        onSelect: { viewModel.selectedChoice = $0 }
                                    )

                                    InsightsSecondaryEntries(report: report)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 6)
                            .padding(.bottom, 28)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        PageLoadingView(style: .embedded)
                    }
                }
            }
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { viewModel.onAppear() }
            .sheet(item: $viewModel.selectedChoice) { choice in
                InsightsChoiceDetailView(
                    choice: choice,
                    trips: viewModel.contributingTrips(for: choice),
                    weatherSnapshot: viewModel.weatherSnapshot(for:),
                    onDeleteTrip: { tripID in
                        Task { await viewModel.deleteTripRecord(id: tripID) }
                    }
                )
            }
            .sheet(item: $viewModel.openedTrip) { trip in
                SavedTripDetailView(
                    trip: trip,
                    weatherSnapshot: viewModel.weatherSnapshot(for: trip.id),
                    onDelete: {
                        Task { await viewModel.deleteTripRecord(id: trip.id) }
                    }
                )
            }
        }
    }

    private var pageHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("REVIEW")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text("Insights")
                    .font(.system(size: 32, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
            }

            Spacer(minLength: 8)

            Image("insights_analy_mark")
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func filterBar(report: InsightsReport) -> some View {
        HStack(spacing: 10) {
            Menu {
                ForEach(InsightsPeriod.allCases) { period in
                    Button(period.title) {
                        viewModel.period = period
                    }
                }
            } label: {
                filterChip(
                    title: "Period",
                    value: viewModel.period.title
                )
            }

            Menu {
                ForEach(report.availableSpots) { spot in
                    Button(spot.name) {
                        viewModel.spotFilter = spot
                    }
                }
            } label: {
                filterChip(
                    title: "Location",
                    value: viewModel.spotFilter.name
                )
            }
        }
    }

    private func filterChip(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.secondary)
            HStack(spacing: 4) {
                Text(value)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var emptyRangeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Nothing in this range")
                .font(.system(size: 18, weight: .semibold, design: .serif))
            Text("Try a wider period or another spot. Your completed trips outside this filter stay saved.")
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func refreshableScroll<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .clipped()
        .refreshable {
            await viewModel.refreshFromPull()
        }
    }
}
